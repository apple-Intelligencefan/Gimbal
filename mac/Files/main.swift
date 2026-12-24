import AppKit
import SwiftUI

final class FilesDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let model = FilesModel()
    private var window: NSWindow?
    private var keys: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = "Gimbal Files"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.minSize = NSSize(width: 820, height: 480)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: FilesRoot().environmentObject(model))
        window.center()
        window.setFrameAutosaveName("GimbalFiles")
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.press(event) == true ? nil : event
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// A copy or a move must be allowed to finish.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard FileJobs.shared.busy != nil else { return .terminateNow }
        FileJobs.shared.message = "One moment, the files are still moving."
        return .terminateCancel
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let first = urls.first(where: { $0.isFileURL }) { model.pane.go(first.hasDirectoryPath ? first : first.deletingLastPathComponent()) }
    }

    private var isTyping: Bool { window?.firstResponder is NSTextView }

    /// The keys the Finder has too, that cannot be in a menu.
    private func press(_ event: NSEvent) -> Bool {
        guard event.window === window, !isTyping, !model.palette else { return false }
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        switch (event.keyCode, flags) {
        case (49, []): model.look()
        case (53, []) where model.tool != nil: model.tool = nil
        case (36, []) where model.tool == nil: model.rename()
        case (48, []) where model.panes.count > 1: model.active = 1 - model.active
        case (125, .command): model.pane.open(model.pane.picked)
        case (126, .command): model.pane.up()
        default: return false
        }
        return true
    }

    // MARK: Menu

    @objc private func newFolder() { model.newFolder() }
    @objc private func openPicked() { model.pane.open(model.pane.picked) }
    @objc private func duplicate() { model.duplicate() }
    @objc private func trash() { model.pane.trashPicked() }
    @objc private func copyPath() { model.copyPath() }
    @objc private func back() { model.pane.back() }
    @objc private func forward() { model.pane.on() }
    @objc private func palette() { model.palette.toggle() }
    @objc private func hidden() { model.change { $0.hidden.toggle() } }
    @objc private func two() { model.change { $0.twoPanes.toggle() } }
    @objc private func preview() { model.change { $0.preview.toggle() } }
    @objc private func reload() { model.reloadAll() }
    @objc private func find() { if let field = SearchField.last { window?.makeFirstResponder(field) } }

    // Text fields keep their own copy, paste and undo. The list gets files.
    @objc private func copyFiles() { if isTyping { send(#selector(NSText.copy(_:))) } else { model.pane.copyPicked() } }
    @objc private func pasteFiles() { if isTyping { send(#selector(NSText.paste(_:))) } else { model.pane.paste(move: false) } }
    @objc private func moveFiles() { if !isTyping { model.pane.paste(move: true) } }
    @objc private func chooseAll() { if isTyping { send(#selector(NSText.selectAll(_:))) } else { model.pane.chosen = Set(model.pane.items.map { $0.id }) } }
    @objc private func undoLast() {
        if let editor = window?.firstResponder as? NSTextView { editor.undoManager?.undo() } else { FileJobs.shared.undo { [model] in model.reloadAll() } }
    }

    private func send(_ action: Selector) { NSApp.sendAction(action, to: nil, from: nil) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(trash), #selector(duplicate), #selector(openPicked): return !isTyping && model.tool == nil && !model.pane.chosen.isEmpty
        case #selector(back): return model.pane.canGoBack
        case #selector(forward): return model.pane.canGoOn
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
        add("Gimbal Files") { menu in
            menu.addItem(withTitle: "Hide Gimbal Files", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
            menu.addItem(withTitle: "Quit Gimbal Files", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        }
        add("File") { menu in
            row(menu, "New Folder", #selector(newFolder), "n", [.command, .shift])
            row(menu, "Open", #selector(openPicked), "o")
            row(menu, "Duplicate", #selector(duplicate), "d")
            menu.addItem(.separator())
            row(menu, "Move To Trash", #selector(trash), "\u{8}")
        }
        add("Edit") { menu in
            row(menu, "Undo", #selector(undoLast), "z")
            menu.addItem(.separator())
            menu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
            row(menu, "Copy", #selector(copyFiles), "c")
            row(menu, "Paste", #selector(pasteFiles), "v")
            row(menu, "Move Here", #selector(moveFiles), "v", [.command, .option])
            row(menu, "Copy Path", #selector(copyPath), "c", [.command, .option])
            row(menu, "Select All", #selector(chooseAll), "a")
            row(menu, "Find", #selector(find), "f")
        }
        add("Go") { menu in
            row(menu, "Go Anywhere", #selector(palette), "k")
            row(menu, "Back", #selector(back), "[")
            row(menu, "Forward", #selector(forward), "]")
        }
        add("View") { menu in
            row(menu, "Hidden Files", #selector(hidden), ".", [.command, .shift])
            row(menu, "Two Panes", #selector(two), "2")
            row(menu, "Preview", #selector(preview), "3")
            row(menu, "Read Again", #selector(reload), "r")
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
        FilesDemo.draw()
        exit(0)
    }
    let delegate = FilesDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    // The app only keeps a weak reference to its delegate.
    withExtendedLifetime(delegate) { app.run() }
}
