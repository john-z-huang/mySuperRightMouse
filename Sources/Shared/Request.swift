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

enum RequestDirectory {
    static let home = URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir), isDirectory: true)
    static let url = home.appendingPathComponent("Library/Application Support/FinderEmptyFile/Requests", isDirectory: true)

    static func prepare() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    static func enqueue(_ request: FileRequest) throws -> URL {
        let file = url.appendingPathComponent("\(UUID().uuidString).json")
        try JSONEncoder().encode(request).write(to: file, options: .atomic)
        return file
    }

    static func drain() throws -> [FileRequest] {
        let entries = try FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isRegularFileKey], options: .skipsHiddenFiles)
        return entries.compactMap { entry in
            guard entry.pathExtension == "json",
                  UUID(uuidString: entry.deletingPathExtension().lastPathComponent) != nil,
                  (try? entry.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                  let data = try? Data(contentsOf: entry),
                  (try? FileManager.default.removeItem(at: entry)) != nil,
                  let request = try? JSONDecoder().decode(FileRequest.self, from: data),
                  abs(request.createdAt.timeIntervalSinceNow) < 120 else { return nil }
            return request
        }.sorted { $0.createdAt < $1.createdAt }
    }
}
