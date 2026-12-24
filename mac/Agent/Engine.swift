import AppKit
import IOKit.ps

/// Watches the trigger key, reads the finger, and decides what it means.
///
/// Asleep it costs nothing: the only thing running is one listener for modifier keys. The trackpad is
/// read, and the pointer held, only while the key is down.
final class Engine {
    enum Zone: Equatable { case none, left, right, bottom, buttons, draw }

    private(set) var config = Config()
    private(set) var layout = PadLayout.everywhere
    private(set) var active = false
    /// How often the pad opened and a finger did something, so a check can see that it really works.
    private(set) var opened = 0
    private(set) var used = 0
    var pausedUntil: Date?
    let display = Display()

    private var frontApp: String?
    /// What the user chose. During a test, `config` holds the test version instead.
    private var chosen = Config()
    private var usesTest = false
    private var templates: [Recognizer.Template] = []

    // Key
    private var held = false
    private var latched = false
    private var blocked = false
    private var pressedAt = Date.distantPast
    private var quickTapAt = Date.distantPast
    private var pending: DispatchWorkItem?
    private var watchdog: Timer?
    private var lastTouch = Date()

    // Finger
    private var zone = Zone.none
    private var fingerID: Int32 = -1
    private var start = Pt(x: 0, y: 0)
    private var last = Pt(x: 0, y: 0)
    private var startedAt = Date()
    private var stroke: [Pt] = []
    /// A drawing that waits until you let go of the key.
    private var ready: (action: PadAction, name: String)?
    private var drawing = false
    private var driver: SliderDriver?
    private var button: Int?
    private var holdTimer: DispatchWorkItem?
    private var holdDone = false
    private var several = false
    private var most = 0
    private var severalAt = Date()
    private var severalStart: [Int32: Pt] = [:]
    private var severalMoved = false

    // Pointer
    private var anchor: CGPoint?
    private var swallowUp = false
    private var usedAt = Date.distantPast
    private var touched = false

    // MARK: Settings

    func apply(_ new: Config) {
        chosen = new
        usesTest = Reporter.testing
        config = usesTest ? new.forTesting() : new
        display.apply(config)
        Actions.player = config.players.forTrackpad
        refreshLayout()
        if !config.enabled { close() }
    }

    func appChanged(_ id: String?) {
        // The settings app is not something the pad should follow.
        if id == GB.settingsID || id == GB.agentID { return }
        frontApp = id
        let own = config.layout(for: id)
        Reporter.say("app", ["name": own.name, "own": own.id == PadLayout.everywhereID ? "0" : "1"])
        // Keep the app switcher usable: do not swap the layout under a moving finger.
        if zone == .none { refreshLayout() }
    }

    /// The test page started, stopped, or says it is still there.
    func test(on: Bool, live: Bool) {
        Reporter.listen(on: on, live: live)
        if usesTest != Reporter.testing {
            close()
            apply(chosen)
        }
    }

    private func refreshLayout() {
        // A test always uses the pad for everywhere, so every step knows what to expect.
        layout = config.layout(for: Reporter.testing ? nil : frontApp)
        templates = config.switches.shapes ? Recognizer.templates(layout.shapes) : []
        display.layout = layout
    }

    var isPaused: Bool {
        if let until = pausedUntil { return until > Date() }
        return false
    }

    private var mayOpen: Bool {
        if Reporter.testing { return true }
        guard config.enabled, !isPaused else { return false }
        if let app = frontApp, config.quietApps.contains(app) { return false }
        if config.switches.restOnLowBattery && Battery.isLow(config.feel.lowBattery) { return false }
        return true
    }

    // MARK: Trigger key

    func flagsChanged(_ flags: CGEventFlags) {
        let on = config.trigger.matches(flags.rawValue)
        if on && !held {
            held = true
            pressedAt = Date()
            // The settings app stopped in the middle of a test: go back to the real settings.
            if usesTest && !Reporter.testing { apply(chosen) }
            if latched {
                close()
                blocked = true
                return
            }
            guard mayOpen else { return }
            let work = DispatchWorkItem { [weak self] in self?.openPad() }
            pending = work
            // Start reading at once, so the first touch is never missed.
            TouchReader.shared.start()
            DispatchQueue.main.asyncAfter(deadline: .now() + config.trigger.delay, execute: work)
        } else if !on && held {
            held = false
            pending?.cancel()
            pending = nil
            if blocked {
                blocked = false
                TouchReader.shared.stop()
                return
            }
            // Many people let go of the key while the finger is still on the pad. That drawing counts too, unless it was only a twitch.
            if active, drawing, !latched, config.switches.onRelease, Recognizer.length(stroke) > 0.22 {
                drawing = false
                usedAt = Date()
                finishStroke(released: true)
            }
            if ready != nil {
                fire()
                return
            }
            let quick = Date().timeIntervalSince(pressedAt) < 0.28 && flags.rawValue & TriggerKey.everyBit == 0
            if config.switches.latch && quick && mayOpen {
                if Date().timeIntervalSince(quickTapAt) < 0.5 {
                    quickTapAt = .distantPast
                    openPad()
                    latched = active
                    if latched {
                        Reporter.say("latch")
                        display.flash("Pad Stays Open", symbol: "pin.fill", good: true)
                        return
                    }
                } else {
                    quickTapAt = Date()
                }
            }
            close()
        }
    }

    private func openPad() {
        pending = nil
        guard !active, mayOpen else { return }
        refreshLayout()
        active = true
        opened += 1
        touched = false
        Reporter.say("open")
        lastTouch = Date()
        zone = .none
        several = false
        TouchReader.shared.onFrame = { [weak self] in self?.frame($0) }
        TouchReader.shared.start()
        Taps.shared.padIsOpen(true)
        holdPointer(true)
        display.open()
        // A safety net: if macOS never reports the key going up, let the pointer go anyway.
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.check() }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        watchdog = timer
    }

    private func check() {
        guard active else { return }
        if latched {
            if Date().timeIntervalSince(lastTouch) > 20 { close() }
            return
        }
        let flags = CGEventSource.flagsState(.hidSystemState).rawValue
        let families = config.trigger.keys.reduce(UInt64(0)) { sum, key in
            switch key {
            case .leftCommand, .rightCommand: return sum | CGEventFlags.maskCommand.rawValue
            case .leftOption, .rightOption: return sum | CGEventFlags.maskAlternate.rawValue
            case .leftControl, .rightControl: return sum | CGEventFlags.maskControl.rawValue
            case .leftShift, .rightShift: return sum | CGEventFlags.maskShift.rawValue
            case .fn: return sum | CGEventFlags.maskSecondaryFn.rawValue
            }
        }
        if flags & families != families {
            held = false
            if ready != nil { fire() } else { close() }
        }
    }

    /// Everything goes back to normal here, whatever the reason for closing was.
    func close() {
        pending?.cancel()
        pending = nil
        latched = false
        forget()
        cancelFinger()
        if active {
            active = false
            watchdog?.invalidate()
            watchdog = nil
            reportClose()
            holdPointer(false)
            Taps.shared.padIsOpen(false)
            display.close()
            refreshLayout()
        }
        TouchReader.shared.stop()
    }

    /// For the test page: did the pointer stay where it was, while a finger moved?
    private func reportClose() {
        guard Reporter.testing else { return }
        var held = ""
        if let anchor = anchor, let now = CGEvent(source: nil)?.location {
            held = hypot(now.x - anchor.x, now.y - anchor.y) < 4 ? "1" : "0"
        }
        Reporter.say("close", ["held": held, "touched": touched ? "1" : "0"])
    }

    // MARK: Pointer, clicks and typing

    private func holdPointer(_ hold: Bool) {
        guard config.switches.freezePointer || !hold else { return }
        if hold {
            anchor = CGEvent(source: nil)?.location
            CGAssociateMouseAndMouseCursorPosition(0)
        } else {
            CGAssociateMouseAndMouseCursorPosition(1)
            anchor = nil
        }
    }

    /// Returns nil to keep an event away from the rest of the Mac.
    func padEvent(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        guard active else { return event }
        switch type {
        case .keyDown:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            if latched && code == 53 {
                close()
                return nil
            }
            if config.switches.typingCloses && !latched {
                Reporter.say("typed")
                close()
                blocked = true
            }
            return event

        case .mouseMoved:
            guard let anchor = anchor else { return event }
            let p = event.location
            if abs(p.x - anchor.x) > 1 || abs(p.y - anchor.y) > 1 { CGWarpMouseCursorPosition(anchor) }
            return nil

        case .leftMouseDown:
            let onControl = zone == .left || zone == .right || zone == .bottom || zone == .buttons
            let justUsed = Date().timeIntervalSince(usedAt) < 0.35
            if onControl || drawing || justUsed || !config.switches.middleClicks {
                swallowUp = true
                return nil
            }
            Reporter.say("click", ["plain": config.switches.plainClicks ? "1" : "0"])
            return plain(event)

        case .leftMouseUp:
            if swallowUp {
                swallowUp = false
                return nil
            }
            return plain(event)

        case .leftMouseDragged:
            return swallowUp ? nil : event

        default:
            return event
        }
    }

    /// A middle click can arrive without the trigger key, so it is not a ⌘-click.
    private func plain(_ event: CGEvent) -> CGEvent {
        if config.switches.plainClicks { event.flags = [] }
        return event
    }

    // MARK: Finger

    private func frame(_ fingers: [Finger]) {
        guard active else { return }
        if fingers.isEmpty {
            if several { liftSeveral() } else if zone != .none { lift() }
            touched = true
            fingerID = -1
            zone = .none
            several = false
            return
        }
        lastTouch = Date()

        // Two or more fingers belong to the Mac: scrolling, pinching and swiping stay as they are.
        if fingers.count > 1 {
            if !several {
                cancelFinger()
                several = true
                most = 0
                severalAt = Date()
                severalStart = [:]
                severalMoved = false
            }
            most = max(most, fingers.count)
            for f in fingers {
                if let s = severalStart[f.id] {
                    if hypot(f.x - s.x, f.y - s.y) > 0.04 { severalMoved = true }
                } else {
                    severalStart[f.id] = Pt(x: f.x, y: f.y)
                }
            }
            return
        }
        guard !several, let finger = fingers.first else { return }
        let p = Pt(x: finger.x, y: finger.y)
        if finger.id != fingerID || zone == .none {
            cancelFinger()
            fingerID = finger.id
            land(p)
        } else {
            move(p)
        }
    }

    /// For the check of the edges: a finger that is not there, through the same code as a real one.
    func rehearse(_ path: [Pt], pause: () -> Void) {
        guard !active else { return }
        active = true
        for p in path {
            frame([Finger(id: 1, x: p.x, y: p.y)])
            pause()
        }
        frame([])
        active = false
    }

    private func zoneAt(_ p: Pt) -> Zone {
        let s = config.switches
        let edge = config.feel.edge, row = config.feel.row
        if s.buttons && !layout.buttons.isEmpty && p.y > 1 - row { return .buttons }
        if s.leftSlider && layout.left.kind != .off && p.x < edge { return .left }
        if s.rightSlider && layout.right.kind != .off && p.x > 1 - edge { return .right }
        if s.bottomSlider && layout.bottom.kind != .off && p.y < row { return .bottom }
        return .draw
    }

    static func buttonIndex(_ x: Double, _ buttons: [PadButton]) -> Int {
        let total = buttons.reduce(0) { $0 + $1.weight }
        var edge = 0.0
        for (i, b) in buttons.enumerated() {
            edge += b.weight / max(total, 0.001)
            if x < edge { return i }
        }
        return max(0, buttons.count - 1)
    }

    private func land(_ p: Pt) {
        start = p
        last = p
        startedAt = Date()
        drawing = false
        stroke = []
        zone = zoneAt(p)
        switch zone {
        case .left: driver = SliderDriver(layout.left)
        case .right: driver = SliderDriver(layout.right)
        case .bottom: driver = SliderDriver(layout.bottom)
        case .buttons: point(at: p)
        case .draw: stroke = [p]
        case .none: break
        }
        // Anything else on the pad takes the place of a drawing that waits.
        if zone != .draw { forget() }
        if let driver = driver { display.slider(zone, driver, at: p) }
    }

    private func move(_ p: Pt) {
        switch zone {
        case .left, .right:
            slide(p.y - last.y, p)
        case .bottom:
            slide(p.x - last.x, p)
        case .buttons:
            point(at: p)
        case .draw:
            guard config.switches.shapes else { break }
            if !drawing && distance(p, start) > 0.05 { drawing = true }
            if distance(p, last) < 0.004 { return }
            stroke.append(p)
            if drawing { display.stroke(stroke) }
        case .none:
            break
        }
        last = p
    }

    private func slide(_ delta: Double, _ p: Pt) {
        guard let driver = driver else { return }
        if driver.move(delta) { feedback() }
        display.slider(zone, driver, at: p)
    }

    /// The finger may slide along the row to choose. Sliding down out of the row chooses nothing.
    private func point(at p: Pt) {
        let inside = p.y > 1 - config.feel.row - 0.1
        let now = inside ? Engine.buttonIndex(p.x, layout.buttons) : nil
        if now != button || (now == nil && holdTimer != nil) {
            holdTimer?.cancel()
            holdTimer = nil
            holdDone = false
            let first = button == nil
            button = now
            if let index = now {
                if !first { feedback() }
                armHold(index)
            }
        }
        display.buttons(button, held: holdDone, at: p)
    }

    private func armHold(_ index: Int) {
        guard config.switches.holdButtons, layout.buttons.indices.contains(index),
              !layout.buttons[index].hold.isEmpty else { return }
        let action = layout.buttons[index].hold
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.zone == .buttons, self.button == index else { return }
            self.holdDone = true
            Reporter.say("hold", ["id": self.layout.buttons[index].id])
            self.perform(action)
        }
        holdTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + config.feel.holdTime, execute: work)
    }

    private func lift() {
        let ended = zone
        zone = .none
        if ended != .none { used += 1 }
        holdTimer?.cancel()
        holdTimer = nil
        switch ended {
        case .left, .right, .bottom:
            usedAt = Date()
            if let driver = driver { report(driver, ended) }
            driver?.end()
            driver = nil
            display.fadeSoon()
        case .buttons:
            usedAt = Date()
            if !holdDone, let index = button, layout.buttons.indices.contains(index) {
                Reporter.say("button", ["id": layout.buttons[index].id])
                perform(layout.buttons[index].tap)
            } else if button == nil {
                display.fadeSoon()
            }
            button = nil
            holdDone = false
        case .draw:
            if drawing {
                usedAt = Date()
                finishStroke()
            } else {
                // A tap takes a waiting drawing back.
                forget()
            }
            drawing = false
        case .none:
            break
        }
    }

    private func finishStroke(released: Bool = false) {
        // Work in real proportions, so a round circle on a wide trackpad stays round.
        let wide = TouchReader.shared.aspect
        let drawn = stroke, real = stroke.map { Pt(x: $0.x * wide, y: $0.y) }
        stroke = []
        ready = nil
        guard let match = Recognizer.match(real, templates, strictness: config.feel.strictness, closest: config.switches.closest) else {
            Reporter.say("nomatch")
            Misses.keep(real)
            display.flash("No Match", symbol: "questionmark", good: false)
            return
        }
        Reporter.say("shape", ["id": match.shape.id, "name": match.shape.name])
        // The pad that stays open has no key to let go of.
        guard config.switches.onRelease, !latched, held || released, !match.shape.action.isEmpty else {
            perform(match.shape.action, named: match.shape.name)
            return
        }
        feedback()
        ready = (match.shape.action, match.shape.name)
        display.form(drawn, into: match.shape, wide: wide)
    }

    private func liftSeveral() {
        let quick = Date().timeIntervalSince(severalAt) < 0.25
        guard config.switches.twoFingerTap, quick, !severalMoved, most == 2,
              !layout.twoFingerTap.isEmpty else { return }
        Reporter.say("two")
        perform(layout.twoFingerTap)
    }

    private func cancelFinger() {
        holdTimer?.cancel()
        holdTimer = nil
        driver?.end()
        driver = nil
        button = nil
        holdDone = false
        drawing = false
        stroke = []
        zone = .none
        if ready == nil { display.fadeSoon() }
    }

    /// The key went up: what you drew happens now, and turns into the app it opens.
    private func fire() {
        guard let now = ready else { return }
        ready = nil
        close()
        feedback()
        if config.switches.sounds { NSSound(named: "Tink")?.play() }
        display.release()
        if Reporter.runsActions { Actions.run(now.action) }
    }

    private func forget() {
        guard ready != nil else { return }
        ready = nil
        display.drop()
    }

    private func perform(_ action: PadAction, named name: String? = nil) {
        guard !action.isEmpty else {
            display.fadeSoon()
            return
        }
        feedback()
        if config.switches.sounds { NSSound(named: "Tink")?.play() }
        var title = action.title
        if action.kind == .mute { title = Sound.muted ? "Sound On" : "Muted" }
        if let name = name { title = "\(name)  →  \(title)" }
        display.flash(title, symbol: action.kind.symbol, good: true)
        if Reporter.runsActions { Actions.run(action) }
    }

    private func report(_ driver: SliderDriver, _ zone: Zone) {
        guard Reporter.testing, driver.moved else { return }
        let edge = zone == .left ? "left" : (zone == .right ? "right" : "bottom")
        var changed = driver.steps != 0 || driver.slot.kind == .scroll
        if let first = driver.first, let now = driver.level { changed = abs(first - now) > 0.004 }
        Reporter.say("slider", [
            "edge": edge, "changed": changed ? "1" : "0",
            "level": driver.level.map { String(Int(($0 * 100).rounded())) } ?? "",
        ])
    }

    private func feedback() {
        guard config.switches.haptics else { return }
        if !TouchReader.shared.tick(config.feel.haptic.pattern) {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        }
    }

    private func distance(_ a: Pt, _ b: Pt) -> Double { hypot(a.x - b.x, a.y - b.y) }
}

/// Looked at only when the key is pressed, and at most once a minute.
enum Battery {
    private static var checked = Date.distantPast
    private static var low = false

    static func isLow(_ limit: Int) -> Bool {
        if Date().timeIntervalSince(checked) < 60 { return low }
        checked = Date()
        low = false
        guard let now = read() else { return false }
        low = now.onBattery && now.percent <= limit
        return low
    }

    static func read() -> (percent: Int, onBattery: Bool)? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let percent = d[kIOPSCurrentCapacityKey] as? Int,
                  let state = d[kIOPSPowerSourceStateKey] as? String else { continue }
            return (percent, state == kIOPSBatteryPowerValue)
        }
        return nil
    }
}
