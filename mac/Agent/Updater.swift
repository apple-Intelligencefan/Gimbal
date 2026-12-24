import AppKit
import UserNotifications

/// Looks for a newer Gimbal a few times a day. A script inside the app does the real work, in its own
/// process, so an update costs this app no memory.
final class Updater: NSObject, UNUserNotificationCenterDelegate {
    private var schedule: NSBackgroundActivityScheduler?
    private var running = false
    private var watch: Timer?
    private var told = ""
    /// Tell it with a notification. Yours to switch off.
    var notes = true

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

    // MARK: Notifications

    /// While the script works, look once a second if it found something. It takes a minute at most, a few times a day.
    private func follow() {
        guard notes else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            let now = UpdateState.load()
            guard let self = self, self.notes, now.phase == .building || now.phase == .installing, self.told != now.version else { return }
            self.told = now.version
            Updater.tell("Updating Gimbal To \(now.version)", "It closes for a moment and comes back by itself.")
        }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        watch = timer
    }

    /// Runs when you click the notification.
    var onClick: (() -> Void)?

    func listen() { UNUserNotificationCenter.current().delegate = self }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([.banner, .list]) }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        DispatchQueue.main.async { [weak self] in self?.onClick?() }
        done()
    }

    /// The first start of a new version. Not after the very first installation.
    func arrived(_ config: Config) {
        guard config.switches.updateNotes, News.unseen(welcomed: config.welcomed) else { return }
        let file = Store.shared("news-told")
        guard (try? String(contentsOf: file, encoding: .utf8)) != GB.version else { return }
        try? GB.version.write(to: file, atomically: true, encoding: .utf8)
        let first = News.newest?.items.prefix(3).map { $0.title }.joined(separator: ", ") ?? ""
        Updater.tell("Gimbal \(GB.version) Is Ready", "New: \(first). Click to see everything.")
    }

    /// One notification that changes, instead of a pile of them.
    private static func tell(_ title: String, _ text: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { yes, _ in
            guard yes else { return }
            let note = UNMutableNotificationContent()
            note.title = title
            note.body = text
            center.add(UNNotificationRequest(identifier: "update", content: note, trigger: nil))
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
            DispatchQueue.main.async {
                self?.running = false
                self?.watch?.invalidate()
                self?.watch = nil
            }
        }
        do {
            try process.run()
            running = true
            follow()
        } catch {
            NSLog("Gimbal could not look for an update: \(error.localizedDescription)")
        }
    }
}
