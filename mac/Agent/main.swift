import AppKit
import ApplicationServices
import ServiceManagement

final class AgentDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let engine = Engine()
    private var config = Store.load()
    private var item: NSStatusItem?
    private var waiting: Timer?
    private var resume: Timer?
    private let started = Date()
    private let updater = Updater()
    private let helper = Helper()
    private var goodbye: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Taps.shared.engine = engine
        Taps.shared.onLost = { [weak self] in self?.waitForPermission() }
        engine.appChanged(NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        adopt(config)
        listen()
        leaveNicely()
        updater.onClick = { [weak self] in self?.openSettings() }
        updater.listen()
        updater.arrived(config)
        // A scan that crashed may have left the screen bright.
        if NSRunningApplication.runningApplications(withBundleIdentifier: GB.colorsID).isEmpty { Lamp.repair() }
        if !Taps.shared.install() {
            waitForPermission()
            openSettings()
        } else if !config.welcomed {
            openSettings()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        helper.stop()
        engine.close()
        Taps.shared.remove()
        TouchReader.shared.stopNow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    /// The installer and updates end the app with a signal. Let the pointer and trackpad go first.
    private func leaveNicely() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        goodbye = source
    }

    private func listen() {
        let space = NSWorkspace.shared.notificationCenter
        space.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) {
            [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.engine.appChanged(app?.bundleIdentifier)
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            space.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.engine.close()
                TouchReader.shared.stopNow()
            }
        }
        space.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            TouchReader.shared.forgetDevices()
        }

        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: GB.configChanged, object: nil, queue: .main) { [weak self] note in
            if note.object as? String == String(getpid()) { return }
            self?.adopt(Store.load())
        }
        center.addObserver(forName: GB.ping, object: nil, queue: .main) { [weak self] _ in self?.report() }
        center.addObserver(forName: GB.test, object: nil, queue: .main) { [weak self] note in
            self?.engine.test(on: note.userInfo?["on"] as? String == "1", live: note.userInfo?["live"] as? String == "1")
        }
        center.addObserver(forName: GB.updateNow, object: nil, queue: .main) { [weak self] _ in
            self?.updater.look(byHand: true)
        }
        center.addObserver(forName: GB.askPermission, object: nil, queue: .main) { [weak self] _ in
            self?.askPermission()
        }
    }

    private func adopt(_ new: Config) {
        config = new
        engine.apply(new)
        showIcon(new.switches.menuBarIcon)
        updater.notes = new.switches.updateNotes
        updater.apply(on: new.switches.autoUpdate)
        helper.apply(new)
        // Only touch the login item when the choice and reality differ.
        let service = SMAppService.mainApp
        let isOn = service.status == .enabled
        if new.switches.openAtLogin != isOn {
            do {
                if new.switches.openAtLogin { try service.register() } else { try service.unregister() }
            } catch {
                NSLog("Gimbal could not change the login item: \(error.localizedDescription)")
            }
        }
    }

    // MARK: Permission

    private func askPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        waitForPermission()
    }

    /// Looks every two seconds, and only until the permission is there.
    private func waitForPermission() {
        guard waiting == nil else { return }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] timer in
            guard AXIsProcessTrusted(), Taps.shared.install() else { return }
            timer.invalidate()
            self?.waiting = nil
            self?.report()
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        waiting = timer
    }

    private func report() {
        DistributedNotificationCenter.default().postNotificationName(
            GB.status, object: nil,
            userInfo: [
                "trusted": Taps.shared.ready ? "1" : "0",
                "touch": TouchReader.shared.available ? "1" : "0",
                "memory": String(Usage.memory()),
                "cpu": String(Usage.seconds()),
                "uptime": String(Date().timeIntervalSince(started)),
                "icon": item == nil ? "0" : "1",
                "opened": String(engine.opened), "used": String(engine.used),
                "login": SMAppService.mainApp.status == .enabled ? "1" : "0",
                "volume": Sound.level.map { String($0) } ?? "",
                "light": Light.level.map { String($0) } ?? "",
                "battery": Battery.read().map { String($0.percent) } ?? "",
            ], deliverImmediately: true)
    }

    // MARK: Menu bar

    private func showIcon(_ show: Bool) {
        if show && item == nil {
            let new = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            new.button?.image = AgentDelegate.icon()
            new.button?.toolTip = "Gimbal"
            let menu = NSMenu()
            menu.delegate = self
            new.menu = menu
            item = new
        } else if !show, let old = item {
            NSStatusBar.system.removeStatusItem(old)
            item = nil
        }
        item?.button?.appearsDisabled = !config.needsParts && (!config.enabled || engine.isPaused)
    }

    /// The rings of a gimbal, with something that stays level in the middle.
    private static func icon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let outer = NSBezierPath(ovalIn: NSRect(x: 1.75, y: 1.75, width: 14.5, height: 14.5))
            outer.lineWidth = 1.5
            outer.stroke()
            let inner = NSBezierPath(ovalIn: NSRect(x: -6.4, y: -2.6, width: 12.8, height: 5.2))
            let lean = NSAffineTransform()
            lean.translateX(by: 9, yBy: 9)
            lean.rotate(byDegrees: 35)
            inner.transform(using: lean as AffineTransform)
            inner.lineWidth = 1.3
            inner.stroke()
            NSBezierPath(ovalIn: NSRect(x: 7.3, y: 7.3, width: 3.4, height: 3.4)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let open = NSMenuItem(title: "Open Gimbal…", action: #selector(openSettings), keyEquivalent: ",")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        // Every app you added, with a check mark when it is on.
        for part in config.parts.added {
            let row = NSMenuItem(title: part.title, action: #selector(switchPart(_:)), keyEquivalent: "")
            row.image = NSImage(systemSymbolName: part.symbol, accessibilityDescription: nil)
            row.state = config.isOn(part) ? .on : .off
            row.representedObject = part.rawValue
            row.target = self
            menu.addItem(row)
        }
        if config.parts.added.isEmpty { menu.addItem(withTitle: "No Apps Added Yet", action: nil, keyEquivalent: "") }
        menu.addItem(.separator())
        if config.enabled {
            let pause = NSMenuItem(
                title: engine.isPaused ? "Resume The Trackpad" : "Pause The Trackpad For 1 Hour", action: #selector(pauseOrResume), keyEquivalent: "")
            pause.target = self
            menu.addItem(pause)
        }
        if !Taps.shared.ready {
            let ask = NSMenuItem(title: "Allow Accessibility…", action: #selector(allow), keyEquivalent: "")
            ask.target = self
            menu.addItem(ask)
        }
        menu.addItem(withTitle: "Quit Gimbal", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func switchPart(_ row: NSMenuItem) {
        guard let name = row.representedObject as? String, let part = Part(rawValue: name) else { return }
        config.turn(part, on: !config.isOn(part))
        Store.save(config)
        adopt(config)
    }

    @objc private func pauseOrResume() {
        resume?.invalidate()
        resume = nil
        if engine.isPaused {
            engine.pausedUntil = nil
        } else {
            engine.close()
            engine.pausedUntil = Date().addingTimeInterval(3600)
            let timer = Timer(timeInterval: 3600, repeats: false) { [weak self] _ in
                guard let self = self else { return }
                self.engine.pausedUntil = nil
                self.showIcon(self.config.switches.menuBarIcon)
            }
            timer.tolerance = 30
            RunLoop.main.add(timer, forMode: .common)
            resume = timer
        }
        showIcon(config.switches.menuBarIcon)
    }

    @objc private func allow() { askPermission() }

    /// The settings are a separate app inside this one, so their memory is gone once the window closes.
    @objc private func openSettings() {
        let url = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/Gimbal Settings.app")
        let options = NSWorkspace.OpenConfiguration()
        options.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: options) { _, error in
            if let error = error { NSLog("Gimbal could not open its settings: \(error.localizedDescription)") }
        }
    }
}

MainActor.assumeIsolated {
    if PadCheck.asked { PadCheck.run() }
    let app = NSApplication.shared
    let delegate = AgentDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    // The app only keeps a weak reference to its delegate.
    withExtendedLifetime(delegate) { app.run() }
}
