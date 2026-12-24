import AppKit
import AVFoundation
import SwiftUI

final class ColorsModel: ObservableObject {
    enum Stage: Equatable { case starting, denied, missing, aiming, pouring, result }
    enum Paper: String, CaseIterable, Identifiable {
        case plain = "Plain", glow = "Soft Glow", dots = "Dots"
        var id: String { rawValue }
    }

    @Published var stage = Stage.starting
    @Published var state = ScanWatcher.State.room
    /// What the camera sees right now.
    @Published var live = Tint(r: 1, g: 1, b: 1)
    @Published var tint = Tint(r: 1, g: 1, b: 1)
    /// The scans so far, when you want three.
    @Published var tries: [Tint] = []
    @Published var apart = 0.0
    @Published var book = ScanBook()
    @Published var message: String?
    @Published var measuring = false
    @Published var already = false
    @Published var tuning = false
    /// Nothing but the color.
    @Published var bare = false
    @Published var pouredAt = Date()
    @Published var pour = Pour.liquid
    @Published var changedWallpaper = false
    /// A notch, Gimbal's pill, or only a camera in the edge.
    @Published var crown = Crown.webcam
    private var felt = 0

    private(set) var config = Store.load()
    var settings: ScanSettings { config.parts.colors }
    private let eye = Eye()
    private var watcher = ScanWatcher()
    private(set) var white: WhitePaper?
    /// The history entry that this scan belongs to. A better scan takes its place.
    private var entry: String?
    private var replacing: String?
    private var was: Double?
    private var oldPapers: [(NSScreen, URL)] = []
    private var quiet: DispatchWorkItem?
    private var landing: DispatchWorkItem?
    var onClose: (() -> Void)?

    init(pretend: Bool = false) {
        Theme.shared.adopt(config)
        guard !pretend else { return }
        book = ScanBook.load()
        eye.onPatch = { [weak self] in self?.see($0) }
    }

    // MARK: Scanning

    /// macOS asks for the camera itself, and its question has to be on top. So the screen only lights up after the answer.
    func begin(ready: @escaping () -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            ready()
            aim()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { yes in
                DispatchQueue.main.async { [weak self] in
                    ready()
                    if yes { self?.aim() } else { self?.stage = .denied }
                }
            }
        default:
            stage = .denied
            ready()
        }
    }

    func aim(instead id: String? = nil) {
        guard Eye.camera != nil else {
            stage = .missing
            return
        }
        landing?.cancel()
        replacing = id
        tries = []
        tuning = false
        bare = false
        apart = 0
        message = nil
        watcher = ScanWatcher()
        already = false
        held = false
        state = .room
        withAnimation(Theme.shared.quick) { stage = .aiming }
        lightUp()
        eye.start { [weak self] in self?.stage = .missing }
    }

    private func see(_ patch: Patch) {
        guard stage == .aiming else { return }
        let next = watcher.look(patch)
        if already != watcher.maybeAlreadyThere { already = watcher.maybeAlreadyThere }
        if watcher.knowsRoom && !held {
            held = true
            eye.hold()
        }
        let seen = fixed(patch.tint)
        if live.distance(seen) > 1 { live = seen }
        if state != next { state = next }
        // You feel it filling up, one tick for every eighth.
        var eighth = 0
        if case .holding(let part) = next { eighth = Int(part * 8) }
        if eighth > felt { Haptic.tap(.tick) }
        felt = eighth
        guard case .found(let raw) = next else { return }
        if measuring {
            measuring = false
            if let paper = WhitePaper(seen: raw) {
                white = paper
                say("White paper measured. Now hold up a color.")
            } else {
                say("That does not look like white paper. Try again.")
            }
            watcher.again(after: raw)
            state = watcher.state
            return
        }
        Haptic.tap(.done)
        tries.append(fixed(raw))
        if settings.threeTimes && tries.count < 3 {
            watcher.again(after: raw)
            state = watcher.state
            return
        }
        let end = ScanWatcher.agree(tries)
        apart = tries.count > 1 ? end.apart : 0
        found(end.tint)
    }

    private var held = false

    private func fixed(_ tint: Tint) -> Tint {
        guard let white = white else { return tint }
        return (eye.steady ? white : white.shadeOnly).correct(tint)
    }

    func measureWhite() {
        measuring = true
        watcher.again()
        say("Hold up a sheet of white paper.")
    }

    // MARK: The color

    private func found(_ new: Tint) {
        eye.stop()
        held = false
        let hex = new.hex
        if let id = replacing, book.entries.contains(where: { $0.id == id }) {
            book.replace(id, with: hex)
            entry = id
        } else {
            entry = book.add(hex).id
        }
        replacing = nil
        book.save()
        flow(new)
        if settings.copyAtOnce { put("#" + hex, say: false) }
    }

    /// Runs over the whole screen, from the camera down.
    private func flow(_ new: Tint) {
        // Rounded to the code, so the screen shows exactly what the code says.
        tint = Tint(hex: new.hex) ?? new
        pour = settings.pour == .surprise ? [Pour.liquid, .dots, .rings].randomElement()! : settings.pour
        pouredAt = Date()
        withAnimation(nil) { stage = .pouring }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            Haptic.tap(.line)
            withAnimation(Theme.shared.spring) { self.stage = .result }
            if self.settings.copyAtOnce { self.say("#\(self.tint.hex) is copied.") }
        }
        landing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (Theme.shared.motion ? PourView.length : 0.35), execute: work)
    }

    func show(_ old: ScanEntry) {
        eye.stop()
        held = false
        entry = old.id
        apart = 0
        tuning = false
        flow(old.tint)
    }

    /// The one in the history was wrong.
    func scanAgain() { aim(instead: entry) }
    func scanNew() { aim() }

    func forget(_ old: ScanEntry) {
        book.entries.removeAll { $0.id == old.id }
        if entry == old.id { entry = nil }
        book.save()
    }

    func tune(h: Double? = nil, s: Double? = nil, v: Double? = nil) {
        let now = shade
        shade = (h ?? now.h, s ?? now.s, v ?? now.v)
        tint = Tint(hex: Tint(h: shade.h, s: shade.s, v: shade.v).hex) ?? tint
    }

    /// Kept apart from the color, because a gray has no shade of its own and the slider would jump.
    @Published var shade = (h: 0.0, s: 0.0, v: 0.0)

    func openTuning() {
        if tuning {
            tuning = false
            if let id = entry { book.replace(id, with: tint.hex) }
            book.save()
            if settings.copyAtOnce { put("#" + tint.hex) }
        } else {
            shade = tint.hsv
            tuning = true
        }
    }

    // MARK: Sharing

    func put(_ text: String, say aloud: Bool = true) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        if aloud { say("\(text) is copied.") }
    }

    var link: URL { settings.site.link(tint.hex) }

    func say(_ text: String) {
        quiet?.cancel()
        withAnimation(Theme.shared.quick) { message = text }
        let work = DispatchWorkItem { [weak self] in withAnimation(Theme.shared.quick) { self?.message = nil } }
        quiet = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    /// An A4 sheet, sharp enough to print.
    func saveSheet() {
        let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        guard let data = Sheets.a4(tint) else { return }
        let file = Sheets.free(folder.appendingPathComponent("Color \(tint.hex) A4.png"))
        do {
            try data.write(to: file)
            say("\(file.lastPathComponent) is in Downloads.")
        } catch { say("It could not be saved in Downloads.") }
    }

    func hang(_ paper: Paper) {
        let folder = Store.folder.appendingPathComponent("Colors", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let before = NSScreen.screens.compactMap { screen in NSWorkspace.shared.desktopImageURL(for: screen).map { (screen, $0) } }
        var done = false
        for screen in NSScreen.screens {
            let size = screen.convertRectToBacking(screen.frame).size
            // macOS remembers a picture by its name, so every one has its own.
            let file = folder.appendingPathComponent("\(tint.hex)-\(paper.id)-\(Int(size.width))x\(Int(size.height)).png")
            guard let data = Sheets.wallpaper(tint, paper, Int(size.width), Int(size.height)), (try? data.write(to: file)) != nil else { continue }
            if (try? NSWorkspace.shared.setDesktopImageURL(file, for: screen, options: [:])) != nil { done = true }
        }
        guard done else {
            say("The wallpaper could not be changed.")
            return
        }
        if oldPapers.isEmpty { oldPapers = before }
        changedWallpaper = true
        say(config.isOn(.wallpapers) ? "It is on your desktop, until Gimbal's Wallpapers choose the next one." : "It is on your desktop.")
    }

    func putBack() {
        for (screen, url) in oldPapers { try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:]) }
        oldPapers = []
        changedWallpaper = false
        say("Your old wallpaper is back.")
    }

    // MARK: The light

    private func lightUp() {
        guard settings.fullLight, was == nil, let now = Light.level else { return }
        was = now
        Light.set(1)
    }

    func restoreLight() {
        guard let old = was else { return }
        was = nil
        Light.set(old)
    }

    func leave() {
        if tuning { openTuning() }
        eye.stop()
        restoreLight()
    }
}
