import AppKit

// "Gimbal Cargo" in Applications. It only opens the Cargo that lives inside Gimbal, so it never needs an update of its own.
let inside = "Contents/Helpers/Gimbal Cargo.app"
let places = [NSWorkspace.shared.urlForApplication(withBundleIdentifier: "local.gimbal.agent"), URL(fileURLWithPath: "/Applications/Gimbal.app")]
let cargo = places.compactMap { $0?.appendingPathComponent(inside) }.first { FileManager.default.fileExists(atPath: $0.path) }
if let cargo = cargo {
    let how = NSWorkspace.OpenConfiguration()
    how.activates = true
    NSWorkspace.shared.openApplication(at: cargo, configuration: how) { _, _ in exit(0) }
    RunLoop.main.run(until: Date().addingTimeInterval(20))
} else {
    NSApplication.shared.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "Gimbal Is Not On This Mac"
    alert.informativeText = "Cargo is a part of Gimbal. Install Gimbal again, or throw this app away."
    alert.runModal()
}
