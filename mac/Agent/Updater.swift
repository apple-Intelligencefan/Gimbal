import AppKit

/// Looks for a newer Gimbal a few times a day. A script inside the app does the real work, in its own
/// process, so an update costs this app no memory.
final class Updater {
    private var schedule: NSBackgroundActivityScheduler?
    private var running = false

    func apply(on: Bool) {
        let wanted = on && !GB.updateHost.isEmpty
        if wanted && schedule == nil {
            // macOS picks a moment that suits the battery.
            let new = NSBackgroundActivityScheduler(identifier: "local.gimbal.update")
            new.repeats = true
            new.interval = 6 * 3600
            new.tolerance = 2 * 3600
            new.qualityOfService = .background
            new.schedule { [weak self] done in
                DispatchQueue.main.async {
                    self?.look(byHand: false)
                    done(.finished)
                }
            }
            schedule = new
            DispatchQueue.main.asyncAfter(deadline: .now() + 90) { [weak self] in
                guard let self = self, self.schedule != nil,
                      Date().timeIntervalSince(UpdateState.load().at) > 6 * 3600 else { return }
                self.look(byHand: false)
            }
        } else if !wanted {
            schedule?.invalidate()
            schedule = nil
        }
    }

    /// By itself it only installs at a quiet moment: settings closed, and on the charger or with enough battery.
    func look(byHand: Bool) {
        guard !running, !GB.updateHost.isEmpty,
              let script = Bundle.main.url(forResource: "update", withExtension: "sh") else { return }
        let settingsOpen = !NSRunningApplication.runningApplications(withBundleIdentifier: GB.settingsID).isEmpty
        var enoughPower = true
        if let battery = Battery.read() { enoughPower = !battery.onBattery || battery.percent > 50 }
        let install = byHand || (!settingsOpen && enoughPower)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [
            script.path, install ? "install" : "check", GB.updateHost, GB.version, Bundle.main.bundlePath,
            byHand ? "again" : "quiet",
        ]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.qualityOfService = byHand ? .userInitiated : .background
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.running = false }
        }
        do {
            try process.run()
            running = true
        } catch {
            NSLog("Gimbal could not look for an update: \(error.localizedDescription)")
        }
    }
}
