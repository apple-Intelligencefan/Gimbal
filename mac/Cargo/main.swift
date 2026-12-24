import AppKit
import SwiftUI

final class CargoDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let model = CargoModel()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1140, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = "Gimbal Cargo"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.minSize = NSSize(width: 940, height: 580)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: CargoRoot().environmentObject(model))
        window.center()
        window.setFrameAutosaveName("GimbalCargo")
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        model.load()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Files on their way must be allowed to arrive.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard FileJobs.shared.busy != nil || model.work != nil else { return .terminateNow }
        FileJobs.shared.message = "One moment, Cargo is still busy."
        window?.makeKeyAndOrderFront(nil)
        return .terminateCancel
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let first = urls.first(where: { $0.isFileURL }) { model.enter(first.hasDirectoryPath ? first : first.deletingLastPathComponent()) }
    }

    private var isTyping: Bool { window?.firstResponder is NSTextView }

    @objc private func trash() { model.askTrash() }
    @objc private func keep() { model.toggleKeep() }
    @objc private func show() { model.showInFinder() }
    @objc private func up() { model.up() }
    @objc private func hidden() {
        model.change { $0.hidden.toggle() }
        model.load()
    }
    @objc private func faster() { model.faster(true) }
    @objc private func slower() { model.faster(false) }
    @objc private func reload() { model.load() }
    @objc private func chooseAll() { if isTyping { NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil) } else { model.pick { _ in true } } }
    @objc private func copyIt() { if isTyping { NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil) } else { model.copyPaths() } }
    @objc private func undoLast() { if let editor = window?.firstResponder as? NSTextView { editor.undoManager?.undo() } else { model.undo() } }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(trash), #selector(keep), #selector(show): return !isTyping && model.review == nil && model.room.isList && !model.chosenRows.isEmpty
        case #selector(up): return model.room == .all && model.folder.path != "/"
        case #selector(hidden):
            item.state = model.settings.hidden ? .on : .off
            return true
        default: return true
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
        func row(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String, _ flags: NSEvent.ModifierFlags = .command) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = flags
            item.target = self
            menu.addItem(item)
        }
        add("Gimbal Cargo") { menu in
            menu.addItem(withTitle: "Hide Gimbal Cargo", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
            menu.addItem(withTitle: "Quit Gimbal Cargo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        }
        add("File") { menu in
            row(menu, "Show In Finder", #selector(show), "r", [.command, .shift])
            row(menu, "Keep", #selector(keep), "k")
            menu.addItem(.separator())
            row(menu, "Move To Trash", #selector(trash), "\u{8}")
        }
        add("Edit") { menu in
            row(menu, "Undo", #selector(undoLast), "z")
            menu.addItem(.separator())
            menu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
            row(menu, "Copy", #selector(copyIt), "c")
            menu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
            row(menu, "Select All", #selector(chooseAll), "a")
        }
        add("View") { menu in
            row(menu, "Folder Above", #selector(up), "[")
            row(menu, "Hidden Files", #selector(hidden), ".", [.command, .shift])
            row(menu, "Look Again", #selector(reload), "r")
            menu.addItem(.separator())
            row(menu, "Glide Faster", #selector(faster), "+")
            // On many keyboards + needs Shift. The key itself works too.
            row(menu, "Glide Faster", #selector(faster), "=")
            menu.items.last?.isHidden = true
            menu.items.last?.allowsKeyEquivalentWhenHidden = true
            row(menu, "Glide Slower", #selector(slower), "-")
        }
        add("Window") { menu in
            menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
            menu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        }
        return main
    }
}

// Another program that stops listening may not take Cargo down with it.
signal(SIGPIPE, SIG_IGN)

MainActor.assumeIsolated {
    let app = NSApplication.shared
    if Pictures.folder != nil {
        app.setActivationPolicy(.accessory)
        CargoDemo.draw()
        exit(0)
    }
    let delegate = CargoDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    // The app only keeps a weak reference to its delegate.
    withExtendedLifetime(delegate) { app.run() }
}
