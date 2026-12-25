import AppKit
import SwiftUI

/// Explains the one permission, and disappears by itself once it is given.
struct PermissionBar: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").foregroundColor(model.hot).font(.system(size: 18))
            VStack(alignment: .leading, spacing: 2) {
                Text(model.status.running ? "One Permission Left" : "Gimbal Is Not Running")
                    .font(.system(size: 13, weight: .bold)).foregroundColor(Ink.sand)
                Text(model.status.running
                     ? "Turn on Gimbal under Accessibility. The trackpad, windows and volume keys need it."
                     : "Start it to use your apps.")
                    .font(.system(size: 11.5)).foregroundColor(Ink.muted)
            }
            Spacer()
            if model.status.running {
                Button("Allow…") {
                    model.askPermission()
                    model.openPrivacySettings()
                }
                .buttonStyle(SoftButton(color: model.hot, strong: true))
            } else {
                Button("Start Gimbal") { model.startAgent() }.buttonStyle(SoftButton(color: model.hot, strong: true))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .glass(round: 18, strong: true, inside: true)
        .padding([.top, .horizontal], 14)
    }
}

struct Toast: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        if let text = model.message {
            Text(text).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Ink.sand)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Capsule(style: .circular).fill(Ink.raised))
                .overlay(Capsule(style: .circular).strokeBorder(model.hot.opacity(0.6)))
                .padding(.bottom, 20)
                .task(id: text) {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    if !Task.isCancelled { model.message = nil }
                }
        }
    }
}

final class SettingsDelegate: NSObject, NSApplicationDelegate {
    private let model = SettingsModel()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1060, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = "Gimbal"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = Palette.ink
        // Normal colors are plenty here, and half the work of the deep ones.
        window.depthLimit = .twentyfourBitRGB
        window.colorSpace = .sRGB
        window.minSize = NSSize(width: 1000, height: 620)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RootView().environmentObject(model).environmentObject(model.tester))
        window.center()
        window.setFrameAutosaveName("GimbalSettings")
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Closing the window ends this app, and all the memory it used is free again.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        model.tester.stop()
        model.saveNow()
        TouchReader.shared.stopNow()
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    @objc private func undoChange() {
        // Text fields keep their own undo.
        if let editor = window?.firstResponder as? NSTextView, let manager = editor.undoManager, manager.canUndo {
            manager.undo()
        } else {
            model.undo()
        }
    }

    private func makeMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ build: (NSMenu) -> Void) {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            build(menu)
            item.submenu = menu
            main.addItem(item)
        }
        add("Gimbal") { menu in
            menu.addItem(withTitle: "Hide Gimbal", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
            menu.addItem(withTitle: "Close Gimbal", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        }
        add("Edit") { menu in
            let undo = NSMenuItem(title: "Undo", action: #selector(undoChange), keyEquivalent: "z")
            undo.target = self
            menu.addItem(undo)
            menu.addItem(.separator())
            menu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
            menu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
            menu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
            menu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        }
        add("Window") { menu in
            menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
            menu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        }
        return main
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    if Pictures.folder != nil {
        app.setActivationPolicy(.accessory)
        Demo.draw()
        exit(0)
    }
    let delegate = SettingsDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    // The app only keeps a weak reference to its delegate.
    withExtendedLifetime(delegate) { app.run() }
}
