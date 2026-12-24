import AppKit

/// Cargo is an app of its own, so it uses nothing until you open it. Here are only its shortcut and its place in Applications.
final class CargoPart: NSObject, PartHost {
    static let doorID = "local.gimbal.cargo.door"
    private var hasDoor: Bool?

    func apply(_ config: Config) {
        HotKeys.shared.set("cargo", [(config.parts.cargo.shortcut, { CargoPart.open() })])
        door(config.parts.cargo.ownApp)
    }

    func stop() {
        HotKeys.shared.clear("cargo")
        NSRunningApplication.runningApplications(withBundleIdentifier: GB.cargoID).forEach { $0.terminate() }
        // Gimbal that only quits leaves the app in Applications. Switching Cargo off takes it away.
        if !Store.load().parts.cargo.on { door(false) }
    }

    static func open() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Cargo.app")
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        NSWorkspace.shared.openApplication(at: app, configuration: how, completionHandler: nil)
    }

    /// Puts a small app in Applications that opens Cargo, or takes it away again. It only ever touches its own.
    private func door(_ wanted: Bool) {
        guard hasDoor != wanted, CommandLine.arguments.count < 2 else { return }
        hasDoor = wanted
        DispatchQueue.global(qos: .utility).async {
            let files = FileManager.default
            let door = URL(fileURLWithPath: "/Applications/Gimbal Cargo.app")
            let isThere = files.fileExists(atPath: door.path)
            guard !isThere || Bundle(url: door)?.bundleIdentifier == CargoPart.doorID else { return }
            if wanted && !isThere, let own = Bundle.main.url(forResource: "Gimbal Cargo", withExtension: "app") {
                try? files.copyItem(at: own, to: door)
            } else if !wanted && isThere {
                try? files.removeItem(at: door)
            }
        }
    }
}
