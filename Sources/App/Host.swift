import AppKit
import OSLog

private let log = Logger(subsystem: "local.finder-empty-file.menu", category: "Host")

@main
final class EmptyFileApp: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = EmptyFileApp()
        app.delegate = delegate
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try RequestDirectory.prepare()
            for request in try RequestDirectory.drain() {
                switch request {
                case .file(let file): createFile(for: file)
                case .terminal(let terminal): openTerminal(for: terminal)
                }
            }
        } catch {
            showError("无法读取 Finder 请求。", title: "无法完成右键操作")
        }
        NSApp.terminate(nil)
    }

    private func openTerminal(for request: TerminalRequest) {
        guard request.folder.isFileURL else { return }
        var isDirectory = ObjCBool(false)
        guard FileManager.default.fileExists(atPath: request.folder.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            showError("当前文件夹已移动、不可访问或已被移除。", title: "无法在终端中进入目录")
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = [
            "-e", "on run argv",
            "-e", "tell application \"Terminal\"",
            "-e", "activate",
            "-e", "«event coredosc» (\"cd \" & item 1 of argv)",
            "-e", "end tell",
            "-e", "end run",
            ShellPath.argument(for: request.folder),
        ]
        let errorPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errorPipe
        do {
            try process.run()
            let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            if process.terminationStatus != 0 {
                let detail = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                log.error("Unable to open Terminal: \(detail, privacy: .public)")
                showError("无法控制“终端”。请在系统设置的“隐私与安全性 → 自动化”中允许本应用控制“终端”。", title: "无法在终端中进入目录")
            }
        } catch {
            log.error("Unable to launch osascript: \(error.localizedDescription, privacy: .public)")
            showError("无法启动“终端”命令。", title: "无法在终端中进入目录")
        }
    }

    private func createFile(for request: FileRequest) {
        guard request.folder.isFileURL else { return }
        var isDirectory = ObjCBool(false)
        guard FileManager.default.fileExists(atPath: request.folder.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            showError("当前文件夹已移动、不可访问或已被移除。")
            return
        }

        if request.format != .custom {
            let result = createUsingSharedRules(request)
            if result.status != 0 { showError(result.message) }
            return
        }

        var name = "未命名.txt"
        var message = "保存到「\(request.folder.lastPathComponent)」。输入完整文件名，例如「读书笔记.md」。"
        while let answer = prompt(for: name, message: message) {
            let result = createUsingSharedRules(request, name: answer)
            if result.status == 0 { return }
            if result.status != 2 {
                showError(result.message)
                return
            }
            name = answer
            message = result.message
        }
    }

    private func createUsingSharedRules(_ request: FileRequest, name: String? = nil) -> (status: Int32, message: String) {
        guard let bridge = Bundle.main.url(forResource: "create-from-finder", withExtension: "pl"),
              let rules = Bundle.main.url(forResource: "create-empty-file", withExtension: "pl") else {
            return (1, "找不到文件创建规则。请重新安装应用。")
        }
        let errorPipe = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [bridge.path, rules.path, request.format.rawValue, request.folder.path] + (name.map { [$0] } ?? [])
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errorPipe
        do {
            try process.run()
        } catch {
            return (1, "无法运行文件创建工具。")
        }
        let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let message = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
        if process.terminationStatus == 0 { log.info("Empty file created") }
        return (process.terminationStatus, message.isEmpty ? "创建文件时发生错误。" : message)
    }

    private func prompt(for name: String, message: String) -> String? {
        let alert = NSAlert()
        alert.messageText = "新建空白文件"
        alert.informativeText = message
        alert.addButton(withTitle: "创建")
        let cancel = alert.addButton(withTitle: "取消")
        cancel.keyEquivalent = "\u{1b}"
        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 25))
        input.stringValue = name
        alert.accessoryView = input
        alert.window.initialFirstResponder = input
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn ? input.stringValue : nil
    }

    private func showError(_ message: String, title: String = "无法新建空白文件") {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        NSApp.activate()
        alert.runModal()
    }
}
