import AppKit

/// Color Scan is a process of its own, so the camera and its memory are gone the moment you close it. Only its shortcut lives here.
final class ColorsPart: NSObject, PartHost {
    func apply(_ config: Config) {
        HotKeys.shared.set("colors", [(config.parts.colors.shortcut, { ColorsPart.open() })])
    }

    func stop() {
        HotKeys.shared.clear("colors")
        NSRunningApplication.runningApplications(withBundleIdentifier: GB.colorsID).forEach { $0.terminate() }
    }

    static func open() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Colors.app")
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        NSWorkspace.shared.openApplication(at: app, configuration: how, completionHandler: nil)
    }
}
