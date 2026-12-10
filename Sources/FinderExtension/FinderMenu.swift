import AppKit
import FinderSync
import OSLog

private let log = Logger(subsystem: "local.finder-empty-file.menu", category: "FinderSync")

@objc(EmptyFileFinderMenu)
final class EmptyFileFinderMenu: FIFinderSync {
    private let controller = FIFinderSyncController.default()
    private let appURL = Bundle(for: EmptyFileFinderMenu.self).bundleURL.deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    override init() {
        super.init()
        controller.directoryURLs = [
            URL(fileURLWithPath: "/", isDirectory: true),
            RequestDirectory.home,
            URL(fileURLWithPath: "/Volumes/", isDirectory: true),
        ]
        log.info("Finder extension initialized")
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let target: URL
        switch menuKind {
        case .contextualMenuForContainer:
            guard let folder = containerURL() else { return nil }
            target = folder
        case .contextualMenuForItems:
            guard let item = selectedURL() else { return nil }
            target = item
        default:
            return nil
        }

        let menu = NSMenu()
        let copyAction = menuKind == .contextualMenuForContainer
            ? #selector(copyContainerPath(_:)) : #selector(copySelectedPath(_:))
        let copy = NSMenuItem(title: "复制绝对路径（Shell）", action: copyAction, keyEquivalent: "")
        copy.target = self
        menu.addItem(copy)

        let terminalAction = menuKind == .contextualMenuForContainer
            ? #selector(openContainerInTerminal(_:)) : #selector(openSelectionInTerminal(_:))
        let terminal = NSMenuItem(title: isDirectory(target) ? "在终端中进入此目录" : "在终端中进入所在目录",
                                  action: terminalAction, keyEquivalent: "")
        terminal.target = self
        menu.addItem(terminal)

        guard menuKind == .contextualMenuForContainer else { return menu }
        menu.addItem(.separator())
        let submenu = NSMenu()
        let heading = NSMenuItem(title: "新建空白文件", action: nil, keyEquivalent: "")
        for (index, format) in FileFormat.allCases.enumerated() {
            if format == .custom { submenu.addItem(.separator()) }
            let item = NSMenuItem(title: format.label, action: #selector(createFile(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            submenu.addItem(item)
        }
        heading.submenu = submenu
        menu.addItem(heading)
        return menu
    }

    private func containerURL() -> URL? {
        guard let url = controller.targetedURL(), url.isFileURL else { return nil }
        return url
    }

    private func selectedURL() -> URL? {
        guard let items = controller.selectedItemURLs(), items.count == 1,
              let url = items.first, url.isFileURL else { return nil }
        return url
    }

    @objc private func copyContainerPath(_ item: NSMenuItem) {
        guard let target = containerURL() else {
            log.error("Missing Finder container for copy action")
            return
        }
        copyPath(target)
    }

    @objc private func copySelectedPath(_ item: NSMenuItem) {
        guard let target = selectedURL() else {
            log.error("Missing Finder selection for copy action")
            return
        }
        copyPath(target)
    }

    private func copyPath(_ target: URL) {
        NSPasteboard.general.clearContents()
        if !NSPasteboard.general.setString(ShellPath.argument(for: target), forType: .string) {
            log.error("Unable to write path to pasteboard")
        }
    }

    @objc private func openContainerInTerminal(_ item: NSMenuItem) {
        guard let target = containerURL() else {
            log.error("Missing Finder container for Terminal action")
            return
        }
        openTerminal(for: target)
    }

    @objc private func openSelectionInTerminal(_ item: NSMenuItem) {
        guard let target = selectedURL() else {
            log.error("Missing Finder selection for Terminal action")
            return
        }
        openTerminal(for: target)
    }

    private func openTerminal(for target: URL) {
        let folder = isDirectory(target) ? target : target.deletingLastPathComponent()
        do {
            let request = try RequestDirectory.enqueue(TerminalRequest(folder: folder))
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, error in
                guard let error else { return }
                try? FileManager.default.removeItem(at: request)
                self.report(error, action: "在终端中进入目录")
            }
        } catch {
            report(error, action: "在终端中进入目录")
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        var directory = ObjCBool(false)
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) && directory.boolValue
    }

    @objc private func createFile(_ item: NSMenuItem) {
        guard FileFormat.allCases.indices.contains(item.tag),
              let folder = containerURL() else { return }
        let format = FileFormat.allCases[item.tag]

        do {
            let request = try RequestDirectory.enqueue(FileRequest(folder: folder, format: format))
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, error in
                guard let error else { return }
                try? FileManager.default.removeItem(at: request)
                self.report(error, action: "新建空白文件")
            }
        } catch {
            report(error, action: "新建空白文件")
        }
    }

    private func report(_ error: Error, action: String) {
        log.error("Unable to send Finder request: \(error.localizedDescription, privacy: .public)")
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "无法\(action)"
            let appName = FileManager.default.displayName(atPath: self.appURL.path)
            alert.informativeText = "无法启动「\(appName)」。请检查应用是否仍在「应用程序」文件夹中。"
            NSApp.activate()
            alert.runModal()
        }
    }
}
