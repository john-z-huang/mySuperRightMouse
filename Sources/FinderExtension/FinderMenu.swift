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
        guard menuKind == .contextualMenuForContainer,
              let folder = controller.targetedURL(), folder.isFileURL else { return nil }

        let menu = NSMenu()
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
        log.info("Provided background menu")
        return menu
    }

    @objc private func createFile(_ item: NSMenuItem) {
        guard FileFormat.allCases.indices.contains(item.tag),
              let folder = controller.targetedURL(), folder.isFileURL else { return }
        let format = FileFormat.allCases[item.tag]

        do {
            let request = try RequestDirectory.enqueue(FileRequest(folder: folder, format: format))
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, error in
                guard let error else { return }
                try? FileManager.default.removeItem(at: request)
                self.report(error)
            }
        } catch {
            report(error)
        }
    }

    private func report(_ error: Error) {
        log.error("Unable to send file creation request: \(error.localizedDescription, privacy: .public)")
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "无法新建空白文件"
            let appName = FileManager.default.displayName(atPath: self.appURL.path)
            alert.informativeText = "无法启动「\(appName)」。请检查应用是否仍在「应用程序」文件夹中。"
            NSApp.activate()
            alert.runModal()
        }
    }
}
