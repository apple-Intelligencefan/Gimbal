import AppKit
import SwiftUI

final class ColorsWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class ColorsDelegate: NSObject, NSApplicationDelegate {
    private let model = ColorsModel()
    private var window: NSWindow?
    private var keys: Any?
    private var openedAt = Date.distantPast
    private var goodbye: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.onClose = { NSApp.terminate(nil) }
        // An update or a switch in the settings may end it at any moment. Your brightness comes back first.
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        goodbye = source
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in self?.key(event) == true ? nil : event }
        NSApp.activate(ignoringOtherApps: true)
        model.begin { [weak self] in self?.open() }
    }

    /// On top of everything, on the screen that has the camera.
    private func open() {
        guard window == nil else { return }
        let camera = Eye.camera, name = camera?.localizedName ?? ""
        guard let screen = NSScreen.withCamera(name) else { return }
        // Before the first frame, so the scan starts from the right place.
        model.crown = screen.crown(model.config, camera: name, ownCamera: model.gauge == .sensor || Eye.isBuiltIn(camera))
        let window = ColorsWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        // Above the Dock, the menu bar, the notch and Gimbal's own glass.
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.colorSpace = .sRGB
        window.isReleasedWhenClosed = false
        window.backgroundColor = .white
        window.title = "Color Scan"
        window.contentView = NSHostingView(rootView: ColorsRoot().environmentObject(model))
        window.setFrame(screen.frame, display: true)
        window.alphaValue = 0
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NSAnimationContext.runAnimationGroup { step in
            step.duration = Theme.shared.motion ? 0.25 : 0
            window.animator().alphaValue = 1
        }
        self.window = window
        openedAt = Date()
    }

    private func key(_ event: NSEvent) -> Bool {
        let command = event.modifierFlags.contains(.command)
        switch event.keyCode {
        case 53: // Esc
            model.onClose?()
        case 49: // Space
            guard model.stage == .result else { return false }
            withAnimation(Theme.shared.quick) { model.bare.toggle() }
        case 36: // Return
            if model.stage == .hello {
                model.gotIt()
                return true
            }
            guard model.stage == .result else { return false }
            model.scanNew()
        case 8 where command: // C
            guard model.stage == .result else { return false }
            model.put("#" + model.tint.hex)
        case 12 where command, 13 where command: // Q and W
            model.onClose?()
        default: return false
        }
        return true
    }

    /// The shortcut again starts the next scan.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if model.stage == .result { model.scanNew() }
        return false
    }

    /// Something else came to the front, like the settings after Open Settings. A bright white screen may not stay on top of that.
    func applicationDidResignActive(_ notification: Notification) {
        guard let window = window else { return }
        // Right after the question of macOS about the camera, the front changes hands a few times. That is not you leaving.
        if Date().timeIntervalSince(openedAt) < 2 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { NSApp.activate(ignoringOtherApps: true) }
            return
        }
        if model.stage == .aiming || model.stage == .hello { NSApp.terminate(nil) } else {
            window.level = .normal
            model.pause()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard let window = window else { return }
        window.level = .screenSaver
        model.wake()
    }

    func applicationWillTerminate(_ notification: Notification) { model.leave() }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    if Pictures.folder != nil {
        app.setActivationPolicy(.accessory)
        ColorsDemo.draw()
        exit(0)
    }
    let delegate = ColorsDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    // The app only keeps a weak reference to its delegate.
    withExtendedLifetime(delegate) { app.run() }
}
