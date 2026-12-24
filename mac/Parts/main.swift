import AppKit
import ApplicationServices

/// The second process of Gimbal: the Dock, the notch, widgets and everything else you can see.
/// The background app starts it when one of those is on, and it ends by itself when none is.
final class PartsDelegate: NSObject, NSApplicationDelegate {
    private var goodbye: DispatchSourceSignal?
    private var parent: DispatchSourceProcess?
    private var screens: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        watchParent()
        listen()
        let config = Store.load()
        guard config.needsParts else {
            NSApp.terminate(nil)
            return
        }
        Stage.shared.adopt(config)
    }

    func applicationWillTerminate(_ notification: Notification) { Stage.shared.stop() }

    /// Without the background app nobody could switch this off, so it leaves together with it.
    private func watchParent() {
        let id = getppid()
        guard id > 1 else {
            NSApp.terminate(nil)
            return
        }
        let source = DispatchSource.makeProcessSource(identifier: id, eventMask: .exit, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        parent = source

        signal(SIGTERM, SIG_IGN)
        let ask = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        ask.setEventHandler { NSApp.terminate(nil) }
        ask.resume()
        goodbye = ask
    }

    private func listen() {
        // These messages only ever make Gimbal read its own settings again. No message can press a key or open something.
        let all = DistributedNotificationCenter.default()
        all.addObserver(forName: GB.configChanged, object: nil, queue: .main) { note in
            if note.object as? String == String(getpid()) { return }
            let config = Store.load()
            if config.needsParts { Stage.shared.adopt(config) } else { NSApp.terminate(nil) }
        }
        all.addObserver(forName: GB.ping, object: nil, queue: .main) { [weak self] _ in self?.report() }
        all.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in Stage.shared.sleep(true) }
        all.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in Stage.shared.sleep(false) }

        let space = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            space.addObserver(forName: name, object: nil, queue: .main) { _ in Stage.shared.sleep(true) }
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            space.addObserver(forName: name, object: nil, queue: .main) { _ in Stage.shared.sleep(false) }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            // macOS sends this a few times in a row when a display is connected.
            self?.screens?.cancel()
            let work = DispatchWorkItem { Stage.shared.adopt(Stage.shared.config) }
            self?.screens = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
        }
    }

    private func report() {
        DistributedNotificationCenter.default().postNotificationName(
            GB.partsStatus, object: nil,
            userInfo: [
                "trusted": AXIsProcessTrusted() ? "1" : "0",
                "memory": String(Usage.memory()),
                "cpu": String(Usage.seconds()),
                "uptime": String(Date().timeIntervalSince(Stage.shared.started)),
                "on": Part.allCases.filter { Stage.shared.isRunning($0) }.map { $0.rawValue }.joined(separator: ","),
            ], deliverImmediately: true)
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    if Pictures.folder != nil {
        app.setActivationPolicy(.accessory)
        PartsDemo.draw()
        exit(0)
    }
    if CommandLine.arguments.contains("--trial") {
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        PartsDemo.trial()
        exit(0)
    }
    let delegate = PartsDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    // The app only keeps a weak reference to its delegate.
    withExtendedLifetime(delegate) { app.run() }
}
