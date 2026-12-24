import Foundation

/// Turns the travel of one finger into a level or into steps.
final class SliderDriver {
    let slot: SliderSlot
    /// 0 to 1 for volume and brightness, nil for sliders that only take steps.
    private(set) var level: Double?
    /// The last direction, for the display: 1 up or right, -1 down or left.
    private(set) var direction = 0
    private(set) var steps = 0
    private(set) var moved = false

    /// The level at the start, so a test can see that it really changed.
    let first: Double?
    /// During a test, sliders that would leave the test page only count their steps.
    private let real: Bool
    /// Only for the check of the display: a level that is not the one of this Mac and never reaches it.
    private let pretends: Bool
    private var travel = 0.0
    private var total = 0.0
    private var pixels = 0.0
    private var notch = 0

    init(_ slot: SliderSlot, pretend: Double? = nil) {
        self.slot = slot
        pretends = pretend != nil
        let now: Double?
        switch slot.kind {
        case .volume: now = pretend ?? Sound.level
        case .brightness: now = pretend ?? Light.level
        default: now = nil
        }
        level = now
        first = now
        notch = Int(((now ?? 0) * 16).rounded())
        let harmless: [SliderKind] = [.volume, .brightness, .keyboardLight, .scroll]
        real = Reporter.runsActions || harmless.contains(slot.kind)
    }

    /// `delta` is a part of the pad, up and right are positive. Returns true when a tick should be felt.
    func move(_ delta: Double) -> Bool {
        let d = (slot.inverted ? -delta : delta) * slot.speed
        total += abs(d)
        // A resting finger trembles a little; do not count that as sliding.
        if !moved {
            guard total > 0.012 else { return false }
            moved = true
            if slot.kind == .apps && real { AppSwitcher.begin() }
        }
        direction = d > 0 ? 1 : (d < 0 ? -1 : direction)

        if let now = level {
            let next = min(1, max(0, now + d * 1.15))
            guard next != now else { return false }
            level = next
            if !pretends { (slot.kind == .volume ? Dial.sound : Dial.light).turn(to: next) }
            let at = Int((next * 16).rounded())
            defer { notch = at }
            return at != notch
        }
        if slot.kind == .scroll {
            pixels -= d * 1500
            let whole = pixels.rounded(.towardZero)
            if whole != 0 {
                pixels -= whole
                Synth.scroll(Int32(whole))
            }
            travel += d
            if abs(travel) >= 0.12 { travel = 0; return true }
            return false
        }

        let size = slot.kind.step ?? 0.05
        travel += d
        var ticked = false
        while abs(travel) >= size {
            let up = travel > 0
            travel -= up ? size : -size
            step(up)
            ticked = true
        }
        return ticked
    }

    func end() {
        if slot.kind == .apps { AppSwitcher.end() }
    }

    private func step(_ up: Bool) {
        steps += up ? 1 : -1
        guard real else { return }
        switch slot.kind {
        case .volume: Synth.special(up ? 0 : 1)
        case .brightness: Synth.special(up ? 2 : 3)
        case .keyboardLight: Synth.special(up ? 21 : 22)
        case .zoom: Synth.press(up ? "cmd+=" : "cmd+-")
        case .apps: AppSwitcher.step(forward: up)
        case .tabs: Synth.press(up ? "ctrl+tab" : "ctrl+shift+tab")
        case .desktops: Synth.press(up ? "ctrl+right" : "ctrl+left")
        case .undo: Synth.press(up ? "shift+cmd+z" : "cmd+z")
        case .seek: Media.skip(up ? 5 : -5, Actions.player)
        case .custom: Actions.run(up ? slot.up : slot.down)
        case .off, .scroll: break
        }
    }
}

/// Turns the sound or the brightness on a line of its own, so the display never waits for the Mac's answer.
/// When the finger is faster, only the newest level is used.
final class Dial {
    // Written out on two lines on purpose. As `sound = Dial(Sound.set), light = Dial(Light.set)` in one line, Apple's compiler
    // gave both the first one, and the brightness turned the volume.
    static let sound = Dial { level in Sound.set(level) }
    static let light = Dial { level in Light.set(level) }

    private let work: (Double) -> Void
    private let line = DispatchQueue(label: "local.gimbal.dial", qos: .userInteractive)
    private let lock = NSLock()
    private var next: Double?
    private var busy = false

    init(_ work: @escaping (Double) -> Void) { self.work = work }

    func turn(to level: Double) {
        lock.lock()
        next = level
        let start = !busy
        busy = true
        lock.unlock()
        if start { line.async { self.run() } }
    }

    private func run() {
        while true {
            lock.lock()
            let now = next
            next = nil
            if now == nil { busy = false }
            lock.unlock()
            guard let level = now else { return }
            work(level)
        }
    }
}
