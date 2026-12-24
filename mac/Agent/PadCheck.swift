import AppKit

/// `Gimbal --check-pad` opens the real display, moves a finger that is not there, and counts what gets drawn.
/// `Gimbal --check-edges` moves the brightness and the sound a tiny bit with that finger, and puts them back.
@MainActor
enum PadCheck {
    nonisolated static var asked: Bool { CommandLine.arguments.contains("--check-pad") || onlyEdges }
    /// Each edge has to turn its own level and leave the other alone. In 1.3.1 the left one turned the volume.
    nonisolated private static var onlyEdges: Bool { CommandLine.arguments.contains("--check-edges") }

    static func run() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        wait(0.3)
        var bad = 0
        if onlyEdges {
            if !edge("the left edge turns the brightness", 0.05, { Light.level }, Light.set, not: { Sound.level }) { bad += 1 }
            if !edge("the right edge turns the volume", 0.95, { Sound.level }, Sound.set, not: { Light.level }) { bad += 1 }
            wait(0.1)
            exit(bad == 0 ? 0 : 1)
        }
        for style in DisplayStyle.allCases {
            for (zone, kind) in [(Engine.Zone.right, SliderKind.volume), (.left, .brightness)] {
                var config = Config()
                config.look.style = style
                let display = Display()
                display.apply(config)
                display.open()
                let driver = SliderDriver(SliderSlot(kind), pretend: 0.1)
                display.slider(zone, driver, at: Pt(x: 0.5, y: 0.1))
                wait(0.4)
                let before = display.drawn
                for step in 1...40 {
                    _ = driver.move(0.015)
                    display.slider(zone, driver, at: Pt(x: 0.5, y: 0.1 + Double(step) * 0.015))
                    wait(1.0 / 60)
                }
                let during = display.drawn.pictures - before.pictures
                wait(0.4)
                let goal = driver.level ?? 0, end = display.drawn.level
                let ok = during >= 15 && abs(goal - end) < 0.02
                if !ok { bad += 1 }
                print("  \(ok ? "ok" : "FAILED"): \(style.title), \(kind.title): \(during) new pictures in 40 moves, the finger is at \(Int(goal * 100)) and the bar at \(Int(end * 100))")
                display.close()
                wait(0.1)
            }
        }
        // The line you draw has to grow with the finger.
        let display = Display()
        display.apply(Config())
        display.open()
        let circle = (0...40).map { Pt(x: 0.5 + 0.25 * cos(Double($0) / 6.4), y: 0.5 + 0.35 * sin(Double($0) / 6.4)) }
        display.stroke(Array(circle.prefix(2)))
        wait(0.4)
        let before = display.drawn.pictures
        for end in 3...circle.count {
            display.stroke(Array(circle.prefix(end)))
            wait(1.0 / 60)
        }
        let during = display.drawn.pictures - before
        if during < 15 { bad += 1 }
        print("  \(during >= 15 ? "ok" : "FAILED"): a drawn shape: \(during) new pictures in 39 moves")
        // The line turns into a clean circle and waits, and folds into the app when the key goes up.
        let shape = PadShape(name: "Circle", samples: [circle], action: PadAction(.spotlight))
        for (name, act) in [("the clean drawing", { display.form(circle, into: shape, wide: 1.6) }), ("the opening", { display.release() })] {
            let before = display.drawn.pictures
            act()
            wait(0.55)
            let during = display.drawn.pictures - before
            // A Mac that asks for less motion shows the end at once.
            let least = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 10
            if during < least { bad += 1 }
            print("  \(during >= least ? "ok" : "FAILED"): \(name): \(during) pictures")
        }
        wait(0.1)
        exit(bad == 0 ? 0 : 1)
    }

    private static func edge(_ name: String, _ x: Double, _ own: @escaping () -> Double?, _ set: (Double) -> Void, not other: () -> Double?) -> Bool {
        guard let first = own() else {
            print("  skipped: \(name), this Mac has no such thing")
            return true
        }
        let still = other() ?? 0
        // Towards the side where there is room.
        let way: Double = first > 0.5 ? -1 : 1
        let engine = Engine()
        engine.apply(Config())
        engine.rehearse((0...8).map { Pt(x: x, y: 0.5 + way * Double($0) * 0.008) }, ) { wait(1.0 / 60) }
        // A busy Mac may take a moment. Nothing goes back before it stands still.
        var now = own() ?? first, calm = 0
        for _ in 0..<40 where calm < 6 {
            wait(0.05)
            let next = own() ?? first
            calm = abs(next - now) < 0.001 && abs(next - first) > 0.02 ? calm + 1 : 0
            now = next
        }
        let there = other() ?? 0, slipped = abs(there - still)
        set(first)
        wait(0.2)
        set(first)
        let ok = (now - first) * way > 0.02 && slipped < 0.015
        print("  \(ok ? "ok" : "FAILED"): \(name): from \(Int(first * 100)) to \(Int(now * 100)), and the other one from \(Int(still * 100)) to \(Int(there * 100))")
        return ok
    }

    private static func wait(_ seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        while end.timeIntervalSinceNow > 0 {
            // The same loop as in the running app, so drawing happens the way it always does.
            if let event = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) { NSApp.sendEvent(event) }
        }
    }
}

/// A panel that draws like any other and cannot be seen. For everybody who asks, it is as clear as they made it.
final class GhostPanel: NSPanel {
    private static let faint: CGFloat = 0.004
    override var alphaValue: CGFloat {
        get { super.alphaValue / GhostPanel.faint }
        set { super.alphaValue = newValue * GhostPanel.faint }
    }
}
