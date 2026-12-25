import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Page: String, CaseIterable, Identifiable {
    case pad = "Pad", shapes = "Shapes", ready = "Ready Made", switches = "Switches"
    case key = "Key", look = "Display", feel = "Feel", quiet = "Quiet Apps", test = "Test Mode", about = "About"

    var id: String { rawValue }

    /// The pages inside the tab of the trackpad.
    static let trackpad = allCases.filter { $0 != .test && $0 != .about }

    var symbol: String {
        switch self {
        case .pad: return "rectangle.grid.3x2"
        case .shapes: return "scribble.variable"
        case .ready: return "square.grid.2x2"
        case .switches: return "switch.2"
        case .key: return "command"
        case .look: return "paintpalette"
        case .feel: return "hand.tap"
        case .quiet: return "moon.zzz"
        case .test: return "checklist"
        case .about: return "gauge.with.dots.needle.33percent"
        }
    }
}

enum PadPart: Equatable {
    case left, right, bottom, middle
    case button(String)
}

struct AgentStatus: Equatable {
    var running = false
    var trusted = false
    var touch = true
    var memory = 0.0
    var cpu = 0.0
    var uptime = 0.0
    var icon = false
    var login = false
    var volume: Double?
    var light: Double?
    var battery: Int?
}

/// What the second process says about itself.
struct PartsStatus: Equatable {
    var memory = 0.0
    var cpu = 0.0
    var uptime = 0.0
    var trusted = false
    var on: [Part] = []
}

final class SettingsModel: ObservableObject {
    @Published var config: Config {
        didSet {
            Theme.shared.adopt(config)
            if config != oldValue && !quietly { changed(from: oldValue) }
        }
    }
    @Published var place: Place = .apps
    /// The page inside the trackpad's tab. Choosing one goes there.
    @Published var page: Page = .pad {
        didSet { place = page == .test ? .test : (page == .about ? .about : .part(.trackpad)) }
    }
    @Published var layoutID = PadLayout.everywhereID
    @Published var part: PadPart = .left
    @Published var status = AgentStatus()
    @Published var parts = PartsStatus()
    @Published var update = UpdateState.load()
    /// There is a new version whose changes you have not seen yet.
    @Published var unseen = false
    /// The app whose tutorial is open in its own tab.
    @Published var showing: Part?
    @Published private(set) var guidesSeen: Set<String> = []
    @Published var canUndo = false
    @Published var message: String?

    let tester = Tester()

    private var quietly = false
    private var saving: DispatchWorkItem?
    private var past: [Config] = []
    private var lastPast = Date.distantPast
    private var clock: Timer?
    private var answeredAt = Date.distantPast
    private var partsAnsweredAt = Date.distantPast

    /// Example choices for the pictures. They never reach the settings file.
    private let demo: Bool

    init(demo example: Config? = nil) {
        config = example ?? Store.load()
        demo = example != nil
        Theme.shared.adopt(config)
        if demo { return }
        unseen = News.unseen(welcomed: config.welcomed)
        guidesSeen = Guides.seen()
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: GB.configChanged, object: nil, queue: .main) { [weak self] note in
            if note.object as? String == String(getpid()) { return }
            self?.reload()
        }
        center.addObserver(forName: GB.status, object: nil, queue: .main) { [weak self] note in
            self?.read(note.userInfo)
        }
        center.addObserver(forName: GB.partsStatus, object: nil, queue: .main) { [weak self] note in
            self?.readParts(note.userInfo)
        }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.ping() }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        ping()
    }

    /// Every row asks for these, so they are only worked out when you choose another color.
    var palette: Palette {
        if let ready = mixed, ready.look == config.look { return ready.palette }
        let new = Palette(config.look)
        mixed = (config.look, new)
        return new
    }
    private var mixed: (look: Look, palette: Palette)?
    var hot: Color { Color(nsColor: palette.hot) }
    var warm: Color { Color(nsColor: palette.warm) }

    // MARK: Saving and undo

    private func changed(from old: Config) {
        // Dragging a slider makes many small changes; undo takes them back as one.
        if Date().timeIntervalSince(lastPast) > 0.8 {
            past.append(old)
            if past.count > 40 { past.removeFirst() }
        }
        lastPast = Date()
        canUndo = true
        scheduleSave()
    }

    private func scheduleSave() {
        if demo { return }
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.saving = nil
            Store.save(self.config)
        }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    func saveNow() {
        guard saving != nil else { return }
        saving?.cancel()
        saving = nil
        Store.save(config)
    }

    func undo() {
        guard var old = past.popLast() else { return }
        // Undo is for your choices, not for bringing the welcome screen back.
        old.welcomed = config.welcomed
        quietly = true
        config = old
        quietly = false
        canUndo = !past.isEmpty
        lastPast = .distantPast
        fixSelection()
        scheduleSave()
    }

    private func reload() {
        guard saving == nil else { return }
        quietly = true
        config = Store.load()
        quietly = false
        fixSelection()
    }

    private func fixSelection() {
        if !config.layouts.contains(where: { $0.id == layoutID }) { layoutID = PadLayout.everywhereID }
        if case .button(let id) = part, !layout.buttons.contains(where: { $0.id == id }) { part = .middle }
    }

    // MARK: Apps

    func isOn(_ part: Part) -> Binding<Bool> {
        Binding(get: { self.config.isOn(part) }, set: { self.config.turn(part, on: $0) })
    }

    func add(_ part: Part, open: Bool) {
        config.add(part)
        // The first time you add an app, it shows how it works.
        if open {
            place = .part(part)
            if !guidesSeen.contains(part.rawValue) { showing = part }
        }
    }

    func remove(_ part: Part) {
        config.remove(part)
        if place == .part(part) { place = .apps }
        message = "\(part.title) is gone. Its settings are kept for next time."
    }

    /// One or two words for the card in the launcher.
    func partState(_ part: Part) -> String {
        guard config.isOn(part) else { return "Off" }
        if part == .trackpad { return status.trusted ? "Hold \(config.trigger.title)" : "Needs Permission" }
        return parts.on.contains(part) ? "On" : "Starting"
    }

    func openFiles() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Files.app")
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    func openCargo() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Cargo.app")
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    func openColors() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Colors.app")
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    func sawGuide(_ id: String) {
        guard guidesSeen.insert(id).inserted, !demo else { return }
        Guides.save(guidesSeen)
    }

    func sawNews() {
        unseen = false
        if !demo { News.saw() }
    }

    private func readParts(_ info: [AnyHashable: Any]?) {
        func text(_ key: String) -> String { info?[key] as? String ?? "" }
        var new = PartsStatus()
        partsAnsweredAt = Date()
        new.memory = Double(text("memory")) ?? 0
        new.cpu = Double(text("cpu")) ?? 0
        new.uptime = Double(text("uptime")) ?? 0
        new.trusted = text("trusted") == "1"
        new.on = text("on").split(separator: ",").compactMap { Part(rawValue: String($0)) }
        if !parts.on.isEmpty && place != .about { (new.memory, new.cpu, new.uptime) = (parts.memory, parts.cpu, parts.uptime) }
        if new != parts { parts = new }
    }

    // MARK: The background app

    func ping() {
        if Date().timeIntervalSince(answeredAt) > 5 && status.running { status = AgentStatus() }
        if Date().timeIntervalSince(partsAnsweredAt) > 6 && !parts.on.isEmpty { parts = PartsStatus() }
        DistributedNotificationCenter.default().postNotificationName(
            GB.ping, object: nil, userInfo: nil, deliverImmediately: true)
        let now = UpdateState.load()
        if now != update { update = now }
    }

    func updateNow() {
        DistributedNotificationCenter.default().postNotificationName(
            GB.updateNow, object: nil, userInfo: nil, deliverImmediately: true)
        message = "Looking for a new version."
    }

    /// Only when you press the button, and only to your own server.
    func sendReport(_ text: String) {
        let file = Store.folder.appendingPathComponent("test-report.txt")
        guard (try? text.write(to: file, atomically: true, encoding: .utf8)) != nil,
              let script = gimbalApp.flatMap({ Bundle(url: $0) })?.url(forResource: "update", withExtension: "sh") else {
            message = "The report could not be saved."
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path, "report", GB.updateHost, file.path]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] ended in
            let sent = ended.terminationStatus == 0
            DispatchQueue.main.async {
                self?.message = sent ? "Your report is on your server." : "Your server could not be reached."
            }
        }
        if (try? process.run()) == nil { message = "The report could not be sent." }
    }

    private func read(_ info: [AnyHashable: Any]?) {
        func text(_ key: String) -> String { info?[key] as? String ?? "" }
        answeredAt = Date()
        var new = AgentStatus(
            running: true, trusted: text("trusted") == "1", touch: text("touch") == "1",
            memory: Double(text("memory")) ?? 0, cpu: Double(text("cpu")) ?? 0,
            uptime: Double(text("uptime")) ?? 0, icon: text("icon") == "1", login: text("login") == "1",
            volume: Double(text("volume")), light: Double(text("light")), battery: Int(text("battery")))
        // These change every time, and only About shows them. Anywhere else they made the whole window draw itself again.
        if status.running && place != .about {
            (new.memory, new.cpu, new.uptime) = (status.memory, status.cpu, status.uptime)
            if place != .test { (new.volume, new.light) = (status.volume, status.light) }
        }
        if new != status { status = new }
    }

    /// Settings live at Gimbal.app/Contents/Helpers/Gimbal Settings.app
    private var gimbalApp: URL? {
        let app = Bundle.main.bundleURL
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return app.pathExtension == "app" ? app : nil
    }

    func startAgent() {
        guard let app = gimbalApp else { return }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        NSWorkspace.shared.openApplication(at: app, configuration: options, completionHandler: nil)
    }

    func askPermission() {
        DistributedNotificationCenter.default().postNotificationName(
            GB.askPermission, object: nil, userInfo: nil, deliverImmediately: true)
    }

    func openPrivacySettings() {
        let link = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: link) { NSWorkspace.shared.open(url) }
    }

    // MARK: Layouts

    private var index: Int { config.layouts.firstIndex { $0.id == layoutID } ?? 0 }

    var layout: PadLayout {
        get { config.layouts[index] }
        set { config.layouts[index] = newValue }
    }

    func addLayout(_ new: PadLayout) {
        // One app has one layout. The newest choice wins.
        config.layouts.removeAll { $0.id != PadLayout.everywhereID && !Set($0.apps).isDisjoint(with: new.apps) }
        config.layouts.append(new)
        layoutID = new.id
        part = .middle
        page = .pad
    }

    func addLayout(forApp id: String) {
        if let own = config.layouts.first(where: { $0.apps.contains(id) }) {
            layoutID = own.id
            return
        }
        if let ready = PadTemplate.all.first(where: { $0.apps.contains(id) }) {
            addLayout(ready.layout())
            message = "Started from the ready made \(ready.name) pad."
            return
        }
        var new = PadLayout()
        new.name = AppInfo.name(id)
        new.apps = [id]
        new.left = layout.left
        new.right = layout.right
        new.bottom = layout.bottom
        new.buttons = layout.buttons.map { button in
            var copy = button
            copy.id = UUID().uuidString
            return copy
        }
        addLayout(new)
    }

    func removeLayout() {
        guard layoutID != PadLayout.everywhereID else { return }
        let gone = layoutID
        layoutID = PadLayout.everywhereID
        part = .right
        config.layouts.removeAll { $0.id == gone }
    }

    func use(_ template: PadTemplate, everywhere: Bool) {
        if !everywhere {
            addLayout(template.layout())
            return
        }
        let new = template.layout()
        layoutID = PadLayout.everywhereID
        var base = layout
        base.left = new.left
        base.right = new.right
        base.bottom = new.bottom
        base.buttons = new.buttons
        layout = base
        part = .middle
        page = .pad
    }

    // MARK: Files

    func exportLayout() {
        save(name: "\(layout.name).gimbalpad", data: try? Store.encode(layout))
    }

    func exportAll() {
        save(name: "Gimbal Backup.json", data: try? Store.encode(config))
    }

    private func save(name: String, data: Data?) {
        guard let data = data else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url)
            message = "Saved \(url.lastPathComponent)."
        } catch {
            message = "Could not save: \(error.localizedDescription)"
        }
    }

    /// Takes one layout or a whole backup, and finds out by itself which one it is.
    func importFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) else { return }
        if var one = Store.decodeLayout(data) {
            one.id = UUID().uuidString
            if one.apps.isEmpty {
                layoutID = PadLayout.everywhereID
                one.id = PadLayout.everywhereID
                layout = one
                page = .pad
            } else {
                addLayout(one)
            }
            message = "Added the \(one.name) pad."
        } else if let all = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  all["layouts"] != nil, let whole = Store.decode(data) {
            config = whole
            fixSelection()
            message = "Your backup is back."
        } else {
            message = "That file is not a Gimbal pad or backup."
        }
    }
}

enum AppInfo {
    private static var names: [String: String] = [:]
    private static var icons: [String: NSImage] = [:]

    static func url(_ id: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

    static func name(_ id: String) -> String {
        if let known = names[id] { return known }
        guard let url = url(id) else { return id }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        names[id] = name
        return name
    }

    static func icon(_ id: String) -> NSImage? {
        if let known = icons[id] { return known }
        guard let url = url(id) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        image.size = NSSize(width: 32, height: 32)
        icons[id] = image
        return image
    }

    struct Running: Identifiable {
        let id: String
        let name: String
    }

    /// Every button on the pad has this menu, and asking macOS each time is slow.
    static func running() -> [Running] {
        if Date().timeIntervalSince(askedAt) < 10 { return open }
        askedAt = Date()
        open = ask()
        return open
    }
    private static var open: [Running] = []
    private static var askedAt = Date.distantPast

    private static func ask() -> [Running] {
        var seen = Set<String>()
        var out: [Running] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let id = app.bundleIdentifier, id != GB.settingsID, seen.insert(id).inserted else { continue }
            out.append(Running(id: id, name: app.localizedName ?? id))
        }
        return out.sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    static func choose() -> String? {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.prompt = "Choose"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return Bundle(url: url)?.bundleIdentifier
    }
}
