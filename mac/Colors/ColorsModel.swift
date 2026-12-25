import AppKit
import AVFoundation
import SwiftUI

final class ColorsModel: ObservableObject {
    enum Stage: Equatable { case starting, hello, denied, missing, aiming, pouring, result }
    /// What this Mac measures with.
    enum Gauge { case sensor, camera }
    /// What you have to do now, the same for both.
    enum Moment: Equatable { case room, waiting, takeAway, tooClose, tooFar, noPaper, glare, holding(Double) }
    enum Paper: String, CaseIterable, Identifiable {
        case plain = "Plain", glow = "Soft Glow", dots = "Dots"
        var id: String { rawValue }
    }

    @Published var stage = Stage.starting
    @Published var gauge = Gauge.camera
    @Published var moment = Moment.room
    /// The color sensor gets to know white paper first, once.
    @Published var learning = false
    /// The light that the screen gives at this moment.
    @Published var lamp = SensorWatcher.Lamp.white
    /// Measured with the sensor, or against white paper.
    @Published var exact = true
    /// What the camera sees right now.
    @Published var live = Tint(r: 1, g: 1, b: 1)
    @Published var tint = Tint(r: 1, g: 1, b: 1)
    /// The scans so far, when you want three.
    @Published var tries: [Tint] = []
    @Published var apart = 0.0
    @Published var book = ScanBook()
    @Published var message: String?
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
    private let sensor = LightSensor.shared
    private var feeler = SensorWatcher(paper: nil)
    private var clock: Timer?
    /// The history entry that this scan belongs to. A better scan takes its place.
    private var entry: String?
    private var replacing: String?
    private var oldPapers: [(NSScreen, URL)] = []
    private var quiet: DispatchWorkItem?
    private var landing: DispatchWorkItem?
    var onClose: (() -> Void)?

    init(pretend: Bool = false) {
        Theme.shared.adopt(config)
        guard !pretend else { return }
        book = ScanBook.load()
        eye.onShot = { [weak self] in self?.see($0) }
    }

    // MARK: Scanning

    /// Another Mac measures with something else, and you may know with what.
    func begin(ready: @escaping () -> Void) {
        let own = NSScreen.screens.contains { $0.isBuiltIn }
        gauge = settings.sensor && own && sensor != nil ? .sensor : .camera
        guard gauge == .camera else {
            ready()
            start()
            return
        }
        // macOS asks for the camera itself, and its question has to be on top. So the screen only lights up after the answer.
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            ready()
            start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { yes in
                DispatchQueue.main.async { [weak self] in
                    ready()
                    if yes { self?.start() } else { self?.stage = .denied }
                }
            }
        default:
            stage = .denied
            ready()
        }
    }

    private var told: String { gauge == .sensor ? "toldSensor" : "toldCamera" }

    private func start() {
        if UserDefaults.standard.bool(forKey: told) { aim() } else { stage = .hello }
    }

    func gotIt() {
        UserDefaults.standard.set(true, forKey: told)
        aim()
    }

    func aim(instead id: String? = nil) {
        guard gauge == .sensor || Eye.camera != nil else {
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
        exact = true
        moment = .room
        withAnimation(Theme.shared.quick) { stage = .aiming }
        // The sensor learned white paper at full brightness, so it always measures that way.
        Lamp.on(full: gauge == .sensor || settings.fullLight)
        if gauge == .sensor {
            feeler = SensorWatcher(paper: PaperLamp.load())
            learning = feeler.paper == nil
            clock?.invalidate()
            clock = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in self?.feel() }
        } else {
            let rough = watcher.rough
            watcher = ScanWatcher()
            watcher.rough = rough
            eye.start { [weak self] in self?.stage = .missing }
        }
    }

    private func rest() {
        eye.stop()
        clock?.invalidate()
        clock = nil
        lamp = .white
    }

    /// Fills the ring, and you feel it filling up: one tick for every eighth.
    private func show(_ next: Moment) {
        if moment != next { moment = next }
        var eighth = 0
        if case .holding(let part) = next { eighth = Int(part * 8) }
        if eighth > felt { Haptic.tap(.tick) }
        felt = eighth
    }

    // MARK: With the camera

    private func see(_ shot: Shot) {
        guard stage == .aiming, gauge == .camera else { return }
        let next = watcher.look(shot)
        if live.distance(watcher.live) > 1 { live = watcher.live }
        switch next {
        case .room: show(.room)
        case .waiting: show(.waiting)
        case .takeAway: show(.takeAway)
        case .tooClose: show(.tooClose)
        case .noPaper: show(.noPaper)
        case .glare: show(.glare)
        case .holding(let part): show(.holding(part))
        case .found(let raw):
            ScanLog.add("camera \(watcher.exact ? "with" : "without") paper: \(raw.hex), the camera itself saw \(shot.middle.hex)")
            take(raw, exact: watcher.exact)
            if stage == .aiming {
                watcher.again(after: raw)
                show(.takeAway)
            }
        }
    }

    var needsPaper: Bool { gauge == .camera && !watcher.rough }

    /// Quicker, but the camera only guesses then.
    func withoutPaper() {
        watcher.rough = true
        watcher.again()
        objectWillChange.send()
    }

    // MARK: With the color sensor

    private func feel() {
        guard stage == .aiming, let glow = sensor?.read() else { return }
        let next = feeler.look(glow, at: ProcessInfo.processInfo.systemUptime)
        if let seen = feeler.guess(glow), live.distance(seen) > 1 { live = seen }
        switch next {
        case .room: show(.room)
        case .waiting: show(.waiting)
        case .takeAway: show(.takeAway)
        case .tooClose: show(.tooClose)
        case .tooFar:
            if moment != .tooFar {
                ScanLog.add("too far", feeler, "")
                Haptic.tap(.line)
            }
            show(.tooFar)
        case .holding(let part): show(.holding(part))
        case .found(let raw):
            ScanLog.add(feeler.doubtful ? "sensor anyway" : "sensor", feeler, raw.hex)
            take(raw, exact: !feeler.doubtful)
            if stage == .aiming { feeler.again() }
        case .learned(let paper):
            ScanLog.add("learned", feeler, "")
            paper.save()
            Haptic.tap(.done)
            say("Your Mac knows white paper now. Hold up a color.")
            feeler.again()
        case .failed:
            ScanLog.add("not learned", feeler, "")
            say("That moved, or it was no white paper. Once more.")
            feeler.again(learn: true)
        }
        if learning != (feeler.paper == nil) { learning = feeler.paper == nil }
        if lamp != feeler.lamp {
            lamp = feeler.lamp
            Lamp.keep()
        }
    }

    /// Something small never covers the sensor. Then the color is only about right, and the result says so.
    func measureAnyway() {
        feeler.goOn()
        show(.waiting)
    }

    func learnAgain() {
        feeler.again(learn: true)
        learning = true
        lamp = .white
    }

    private func take(_ raw: Tint, exact good: Bool) {
        Haptic.tap(.done)
        if !good { exact = false }
        tries.append(raw)
        if settings.threeTimes && tries.count < 3 { return }
        let end = ScanWatcher.agree(tries)
        apart = tries.count > 1 ? end.apart : 0
        found(end.tint)
    }

    // MARK: The color

    private func found(_ new: Tint) {
        rest()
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
        rest()
        exact = true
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

    /// Another app is in front of the result: your screen is yours again.
    func pause() { Lamp.off() }
    func wake() { if stage != .starting && stage != .denied && stage != .missing && stage != .hello { Lamp.on(full: gauge == .sensor || settings.fullLight) } }

    func leave() {
        if tuning { openTuning() }
        rest()
        Lamp.off()
    }
}

/// The last scans in figures, on this Mac only. It tells why a color was off, and there is no picture in it.
enum ScanLog {
    static var file: URL { Store.shared("colors-log.txt") }

    static func add(_ text: String) {
        let old = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").suffix(59).map(String.init) ?? []
        let time = ISO8601DateFormatter().string(from: Date())
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (old + ["\(time) \(text)"]).joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    static func add(_ what: String, _ watcher: SensorWatcher, _ end: String) {
        func text(_ g: Glow?) -> String { g.map { String(format: "%.1f/%.1f/%.1f", $0.x, $0.y, $0.z) } ?? "-" }
        let steps = [SensorWatcher.Lamp.white, .black, .red, .green, .blue].filter { watcher.looks[$0] != nil }.map { "\($0.rawValue) \(text(watcher.looks[$0]))" }
        add("\(what) \(end) room \(text(watcher.base)) \(steps.joined(separator: " ")) brightness \(String(format: "%.2f", Light.level ?? -1))")
    }
}
