import Foundation

enum FileFormat: String, CaseIterable, Codable {
    case txt, md, csv, json, yaml, custom

    var label: String {
        self == .custom ? "自定义文件名…" : ".\(rawValue)"
    }
}

struct FileRequest: Codable {
    let folder: URL
    let format: FileFormat
    let createdAt: Date

    init(folder: URL, format: FileFormat) {
        self.folder = folder
        self.format = format
        createdAt = Date()
    }
}

struct TerminalRequest: Codable {
    let folder: URL
    let createdAt: Date
    let action: String

    init(folder: URL) {
        self.folder = folder
        createdAt = Date()
        action = "openTerminal"
    }
}

enum FinderRequest {
    case file(FileRequest)
    case terminal(TerminalRequest)

    var createdAt: Date {
        switch self {
        case .file(let request): request.createdAt
        case .terminal(let request): request.createdAt
        }
    }
}

enum ShellPath {
    static func argument(for url: URL) -> String {
        let path = url.path
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_./-")
        if path.unicodeScalars.allSatisfy({ safe.contains($0) }) { return path }
        return "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

enum RequestDirectory {
    static let home = URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir), isDirectory: true)
    static let url = home.appendingPathComponent("Library/Application Support/FinderEmptyFile/Requests", isDirectory: true)

    static func prepare() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    static func enqueue(_ request: FileRequest) throws -> URL {
        try enqueueEncoded(request)
    }

    static func enqueue(_ request: TerminalRequest) throws -> URL {
        try enqueueEncoded(request)
    }

    private static func enqueueEncoded<T: Encodable>(_ request: T) throws -> URL {
        let file = url.appendingPathComponent("\(UUID().uuidString).json")
        try JSONEncoder().encode(request).write(to: file, options: .atomic)
        return file
    }

    static func drain() throws -> [FinderRequest] {
        let entries = try FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isRegularFileKey], options: .skipsHiddenFiles)
        return entries.compactMap { entry in
            guard entry.pathExtension == "json",
                  UUID(uuidString: entry.deletingPathExtension().lastPathComponent) != nil,
                  (try? entry.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                  let data = try? Data(contentsOf: entry),
                  (try? FileManager.default.removeItem(at: entry)) != nil,
                  let request = decode(data),
                  abs(request.createdAt.timeIntervalSinceNow) < 120 else { return nil }
            return request
        }.sorted { $0.createdAt < $1.createdAt }
    }

    private static func decode(_ data: Data) -> FinderRequest? {
        let decoder = JSONDecoder()
        if let request = try? decoder.decode(FileRequest.self, from: data) {
            return .file(request)
        }
        if let request = try? decoder.decode(TerminalRequest.self, from: data),
           request.action == "openTerminal" {
            return .terminal(request)
        }
        return nil
    }
}
