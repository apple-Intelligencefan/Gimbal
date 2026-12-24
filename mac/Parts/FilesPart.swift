import AppKit

/// The file browser is an app of its own, so it uses nothing until you open it. Only its shortcut lives here.
final class FilesPart: NSObject, PartHost {
    func apply(_ config: Config) {
        HotKeys.shared.set("files", [(config.parts.files.shortcut, { FilesPart.open() })])
    }

    func stop() {
        HotKeys.shared.clear("files")
        NSRunningApplication.runningApplications(withBundleIdentifier: GB.filesID).forEach { $0.terminate() }
    }

    static func open() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Files.app")
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        NSWorkspace.shared.openApplication(at: app, configuration: how, completionHandler: nil)
    }
}
