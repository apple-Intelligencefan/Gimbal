import AppKit

/// `Gimbal --check-pad` opens the real display, moves a finger that is not there, and counts what gets drawn.
/// It never changes the sound or the brightness.
@MainActor
enum PadCheck {
    static var asked: Bool { CommandLine.arguments.contains("--check-pad") }

    static func run() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        wait(0.3)
        var bad = 0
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
            if during < 10 { bad += 1 }
            print("  \(during >= 10 ? "ok" : "FAILED"): \(name): \(during) pictures")
        }
        exit(bad == 0 ? 0 : 1)
    }

    private static func wait(_ seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        while end.timeIntervalSinceNow > 0 {
            // The same loop as in the running app, so drawing happens the way it always does.
            if let event = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) { NSApp.sendEvent(event) }
        }
    }
}
