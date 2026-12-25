import AppKit

// Runs on the Mac before every build. One failure stops the installer from being made.
var failures = 0
var checks = 0

func expect(_ ok: Bool, _ what: String) {
    checks += 1
    if !ok {
        failures += 1
        print("  FAILED: \(what)")
    }
}

// Keys
expect(KeyCombo("shift+cmd+t")?.pretty == "⇧⌘T", "reads a shortcut")
expect(KeyCombo("cmd+nonsense") == nil, "refuses an unknown key")
expect(KeyCombo("ctrl+left")?.flags.contains(.maskSecondaryFn) == true, "arrows carry the fn flag")
expect(KeyCombo.text(code: 17, control: false, option: false, shift: true, command: true) == "shift+cmd+t", "records a shortcut")
for kind in ActionKind.allCases {
    if let combo = kind.combo { expect(KeyCombo(combo) != nil, "\(kind) has a valid shortcut") }
}

// Jumps in music and video
for kind in ActionKind.allCases { expect(NSImage(systemSymbolName: kind.symbol, accessibilityDescription: nil) != nil, "\(kind) has a picture") }
for n in [5, 10, 15, 30] { expect(NSImage(systemSymbolName: "gobackward.\(n)", accessibilityDescription: nil) != nil && NSImage(systemSymbolName: "goforward.\(n)", accessibilityDescription: nil) != nil, "\(n) seconds has its pictures") }
expect(ActionKind.skipBack10.seconds == -10 && ActionKind.skipAhead5.seconds == 5 && ActionKind.playPause.seconds == nil, "a jump knows its seconds")
expect(Media.presses(5) == 1 && Media.presses(-10) == 2 && Media.presses(2) == 1 && Media.presses(9999) == 60, "arrow keys go 5 seconds each")
expect(Media.number(-12.5) == "-12.50", "numbers in a script have a point")
for player in Media.players where NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.id) != nil {
    // Only reads the words that this player understands. Nothing is opened and nothing plays.
    var wrong: NSDictionary?
    let script = NSAppleScript(source: Media.script(player, move: "set spot to spot + (-10.00)", always: false))
    expect(script?.compileAndReturnError(&wrong) == true, "\(player.id) understands a jump: \(wrong?[NSAppleScript.errorMessage] ?? "")")
}

// AI usage
let answer = "limit\tfive\t4\t1798151400\nlimit\tweek\t24\t0\nlimit\tweek:Fable\t130\t1798200000\ntokens\tfive\t12\ntokens\tlife\t99\nsince\t1700000000\nchat\tbusy\t7\t1798133607\tMy: Chat\nchat\toff\t3\t0\t\n"
if let ai = AIUsage.read(answer) {
    expect(ai.fiveHours?.percent == 4 && ai.fiveHours?.reset == Date(timeIntervalSince1970: 1_798_151_400), "reads the 5 hour limit")
    expect(ai.wholeWeek?.percent == 24 && ai.wholeWeek?.reset == nil && ai.limits[2].percent == 100, "reads the weekly limit")
    expect(ai.five == 12 && ai.life == 99 && ai.working == 1 && ai.open == 1 && ai.chats[0].name == "My: Chat", "reads tokens and chats")
} else { expect(false, "reads an answer") }
expect(AIUsage.read("") == nil && AIUsage.read("Permission denied") == nil, "no answer is no numbers")
expect(AIUsage.goodHost("me@box.local") && !AIUsage.goodHost("-oProxyCommand=x@y") && !AIUsage.goodHost("me@-x") && !AIUsage.goodHost("a@b;ls") && !AIUsage.goodHost(""), "takes only a real address")
expect(AIUsage.wait(Date().addingTimeInterval(17820)) == "4h 57m" && AIUsage.wait(Date().addingTimeInterval(-5)) == "Now", "says how long it takes")

// Ready made pads
expect(Set(PadTemplate.all.map { $0.name }).count == PadTemplate.all.count, "every ready made pad has its own name")
for template in PadTemplate.all {
    expect(template.buttons.count <= 8, "\(template.name) has at most 8 buttons")
    for action in template.buttons where action.kind == .keystroke {
        expect(KeyCombo(action.value) != nil, "\(template.name): \(action.value)")
    }
}

// Trigger key
var trigger = Trigger()
expect(trigger.matches(0x100110), "right command opens the pad")
expect(!trigger.matches(0x100108), "left command does not")
expect(!trigger.matches(0x120112), "right command with shift does not")
trigger.eitherSide = true
expect(trigger.matches(0x100108) && trigger.matches(0x100110), "either side works")
trigger.keys = [.leftControl, .leftOption]
trigger.eitherSide = false
expect(trigger.matches(0x21) && !trigger.matches(0x1), "two keys must both be down")

// Settings file
var config = Config()
config.look.theme = .polar
config.layouts[0].buttons.removeLast()
if let data = try? Store.encode(config) {
    expect(Store.decode(data) == config, "settings survive saving")
} else {
    expect(false, "settings can be saved")
}
let old = Data("{\"enabled\":false,\"layouts\":[{\"id\":\"everywhere\",\"name\":\"Everywhere\"}]}".utf8)
expect(Store.decode(old)?.enabled == false, "an older file keeps its choices")
expect(Store.decode(old)?.switches.haptics == true, "an older file gets new switches")
let older = Data("{\"layouts\":[{\"id\":\"everywhere\",\"buttons\":[{\"id\":\"a\",\"tap\":{\"kind\":\"nextTrack\",\"value\":\"\",\"label\":\"\"},\"hold\":{\"kind\":\"none\",\"value\":\"\",\"label\":\"\"},\"weight\":1},{\"id\":\"b\",\"tap\":{\"kind\":\"previousTrack\",\"value\":\"\",\"label\":\"\"},\"hold\":{\"kind\":\"mute\",\"value\":\"\",\"label\":\"\"},\"weight\":1}]}]}".utf8)
if let pad = Store.decode(older)?.layouts.first {
    expect(pad.buttons[0].hold.kind == .skipAhead10 && pad.bottom.kind == .seek, "an older pad gets the jumps")
    expect(pad.buttons[1].hold.kind == .mute, "and keeps what was chosen")
} else { expect(false, "an older pad can be read") }
var still = Config()
still.layouts[0].bottom = SliderSlot(.off)
expect((try? Store.encode(still)).flatMap { Store.decode($0) }?.layouts[0].bottom.kind == .off, "a slider you switch off stays off")
expect(Store.decode(Data("broken".utf8)) == nil, "a broken file is noticed")

// Layouts
var own = PadLayout()
own.apps = ["test.app"]
config.layouts.append(own)
expect(config.layout(for: "test.app").id == own.id, "an app gets its own layout")
expect(config.layout(for: "test.app").shapes.count == StarterShapes.all.count, "and the shared shapes")
expect(config.layout(for: "other.app").id == PadLayout.everywhereID, "other apps get the normal one")
config.switches.appLayouts = false
expect(config.layout(for: "test.app").id == PadLayout.everywhereID, "the switch for app layouts works")

// Shapes, drawn badly on purpose
struct Dice: RandomNumberGenerator {
    var state: UInt64 = 7
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 29)
    }
}
var dice = Dice()
let shapes = StarterShapes.all
let templates = Recognizer.templates(shapes)
var right = 0, wrong = 0, total = 0
for shape in shapes {
    for _ in 0..<60 {
        let turn = Double.random(in: -0.16...0.16, using: &dice)
        let sx = Double.random(in: 0.25...0.9, using: &dice)
        let sy = sx * Double.random(in: 0.82...1.2, using: &dice)
        let stroke = shape.samples[0].map { p -> Pt in
            let x = (p.x - 0.5) * sx, y = (p.y - 0.5) * sy
            return Pt(x: x * cos(turn) - y * sin(turn) + Double.random(in: -0.003...0.003, using: &dice),
                      y: x * sin(turn) + y * cos(turn) + Double.random(in: -0.003...0.003, using: &dice))
        }
        total += 1
        if let match = Recognizer.match(stroke, templates, strictness: 0.5) {
            if match.shape.name == shape.name { right += 1 } else { wrong += 1 }
        }
    }
}
expect(Double(right) / Double(total) > 0.93, "recognizes sloppy shapes (\(right) of \(total))")
expect(wrong == 0, "never runs the wrong shape (\(wrong) of \(total))")
expect(Recognizer.match([Pt(x: 0, y: 0), Pt(x: 0, y: 0)], templates, strictness: 0) == nil, "ignores a tap")

// Circles the way a finger makes them: oval, crooked, from anywhere, not quite closed or too far, getting bigger or smaller
var circles = 0, notCircles = 0
let tries = 300
func roll(_ a: Double, _ b: Double) -> Double { Double.random(in: a...b, using: &dice) }
for _ in 0..<tries {
    let turns = roll(0.86, 1.18) * (Bool.random(using: &dice) ? 1 : -1), start = roll(0, 6.28), flat = roll(0.6, 1), tilt = roll(0, 3.14)
    let grow = roll(-0.16, 0.16), size = roll(0.15, 0.4), steps = Int(roll(24, 100))
    let stroke = (0...steps).map { i -> Pt in
        let part = Double(i) / Double(steps), angle = start + part * turns * 2 * .pi, far = size * (1 + grow * (part - 0.5))
        let x = far * cos(angle), y = far * sin(angle) * flat
        return Pt(x: x * cos(tilt) - y * sin(tilt) + roll(-0.002, 0.002), y: x * sin(tilt) + y * cos(tilt) + roll(-0.002, 0.002))
    }
    if let match = Recognizer.match(stroke, templates, strictness: 0.5) { if match.shape.name == "Circle" { circles += 1 } else { notCircles += 1 } }
}
print("  \(circles) of \(tries) circles like a finger makes them")
expect(Double(circles) / Double(tries) > 0.92, "recognizes a circle that is not perfect (\(circles) of \(tries))")
expect(notCircles <= 2, "and does not take it for something else (\(notCircles))")

// Corners that are cut off and legs that are longer or shorter
var bent = 0, bents = 0, bentWrong = 0
for (name, corners) in [("Check", [(0.1, 0.45), (0.35, 0.15), (0.9, 0.9)]), ("Peak", [(0.1, 0.1), (0.5, 0.9), (0.9, 0.1)]),
                        ("Corner", [(0.2, 0.9), (0.2, 0.1), (0.8, 0.1)]), ("Zigzag", [(0.1, 0.9), (0.9, 0.9), (0.1, 0.1), (0.9, 0.1)])] {
    for _ in 0..<80 {
        let wide = roll(0.7, 1.4)
        let moved = corners.map { ($0.0 * wide + roll(-0.09, 0.09), $0.1 + roll(-0.09, 0.09)) }
        var stroke: [Pt] = []
        for i in 1..<moved.count {
            for step in 0..<20 {
                let t = Double(step) / 20
                stroke.append(Pt(x: moved[i - 1].0 + (moved[i].0 - moved[i - 1].0) * t, y: moved[i - 1].1 + (moved[i].1 - moved[i - 1].1) * t))
            }
        }
        for _ in 0..<3 {
            let was = stroke
            for i in 1..<(was.count - 1) { stroke[i] = Pt(x: (was[i - 1].x + was[i].x + was[i + 1].x) / 3, y: (was[i - 1].y + was[i].y + was[i + 1].y) / 3) }
        }
        bents += 1
        if let match = Recognizer.match(stroke, templates, strictness: 0.5) { if match.shape.name == name { bent += 1 } else { bentWrong += 1 } }
    }
}
expect(Double(bent) / Double(bents) > 0.95 && bentWrong <= 2, "recognizes crooked corners (\(bent) of \(bents), \(bentWrong) wrong)")
let hardest = Date()
_ = Recognizer.match(shapes[0].samples[0], templates, strictness: 0.5)
expect(Date().timeIntervalSince(hardest) < 0.05, "and does it in a moment")

// Test Mode
let plan = TestPlan.steps(Config(), all: true)
expect(Set(plan.map { $0.id }).count == plan.count, "every test step has its own name")
let covered = Set(plan.flatMap { $0.covers })
func switchNames(_ thing: Any, _ part: Part) -> [String] {
    Mirror(reflecting: thing).children.filter { $0.value is Bool }.compactMap { $0.label }.map { part.rawValue + "." + $0 }
}
let every = PartSettings()
let switches = Set(Mirror(reflecting: Switches()).children.compactMap { $0.label })
    .union(switchNames(every.dock, .dock)).union(switchNames(every.island, .island)).union(switchNames(every.widgets, .widgets))
    .union(switchNames(every.menuBar, .menuBar)).union(switchNames(every.windows, .windows)).union(switchNames(every.clipboard, .clipboard))
    .union(switchNames(every.wallpapers, .wallpapers)).union(switchNames(every.files, .files))
    .union(switchNames(every.cargo, .cargo)).union(switchNames(every.colors, .colors))
expect(covered == switches, "every switch has a test: \(covered.symmetricDifference(switches).sorted())")
expect(TestPlan.steps(Config()).allSatisfy { $0.part == .trackpad }, "only apps that are on are tested")
expect(!TestPlan.steps(Store.fresh).contains { $0.way != .automatic }, "an empty Gimbal has nothing to try")
var bare = Config()
bare.enabled = false
bare.switches.shapes = false
bare.layouts[0].buttons = []
bare.layouts[0].shapes = []
bare.layouts[0].left.kind = .off
let tested = bare.forTesting()
let testPad = tested.layout(for: nil)
expect(tested.enabled && tested.switches.shapes && tested.switches.latch, "a test switches everything on")
expect(testPad.buttons.count >= 2 && testPad.buttons.contains { !$0.hold.isEmpty }, "a test pad has buttons to press")
expect(!testPad.shapes.isEmpty && testPad.left.kind != .off && testPad.bottom.kind != .off, "a test pad is complete")
expect(tested.layout(for: "com.apple.finder").id != PadLayout.everywhereID, "a test has a pad for the Finder")

// The new apps
expect(Store.fresh.parts.added.isEmpty && !Store.fresh.enabled, "a new Gimbal starts empty")
expect(Store.decode(old)?.parts.added == [.trackpad], "someone who already had Gimbal keeps the trackpad")
var many = Config()
for part in Part.allCases { many.add(part) }
expect(many.parts.added.count == Part.allCases.count && Part.allCases.allSatisfy { many.isOn($0) }, "adding an app switches it on")
expect(many.needsParts, "visible apps need the second process")
many.remove(.dock)
expect(!many.isOn(.dock) && !many.parts.added.contains(.dock), "removing an app switches it off")
for part in Part.allCases { many.turn(part, on: false) }
expect(!many.needsParts, "nothing on means no second process")
for place in WindowPlace.allCases where !place.standardKey.isEmpty { expect(KeyCombo(place.standardKey) != nil, "\(place.title) has a valid shortcut") }
let placeKeys = WindowPlace.allCases.map { $0.standardKey }.filter { !$0.isEmpty }
expect(Set(placeKeys).count == placeKeys.count, "every place has its own shortcut")
expect(KeyCombo(ClipboardSettings().shortcut) != nil && KeyCombo(FileSettings().shortcut) != nil && KeyCombo(CargoSettings().shortcut) != nil && KeyCombo(ScanSettings().shortcut) != nil, "the other shortcuts are valid")
var desk = WidgetSettings()
for _ in 0..<8 {
    let spot = desk.freeSpot(.small, width: 1440, height: 900)
    let covers = desk.items.contains { spot.x < $0.x + $0.size.width && $0.x < spot.x + 164 && spot.y < $0.y + $0.size.height && $0.y < spot.y + 164 }
    expect(!covers, "a new widget gets a free place")
    desk.items.append(PlacedGadget(.moon, .small, x: spot.x, y: spot.y))
}

// The brightness: a hand on a slider, and the light in the room
var hand = LightJump()
expect(!hand.take(0.5, at: 10), "the first brightness says nothing")
expect(hand.take(0.5625, at: 20), "one press of a key shows")
var touch = LightJump()
_ = touch.take(0.5, at: 10)
let slid = (1...12).map { touch.take(0.5 + Double($0) * 0.02, at: 20 + Double($0) * 0.03) }
expect(slid.contains(true) && slid.last == true, "a slide on the Touch Bar shows")
var sunset = LightJump()
_ = sunset.take(0.8, at: 10)
expect(!(1...100).contains { sunset.take(0.8 - Double($0) * 0.003, at: 20 + Double($0) * 0.05) }, "the light in the room stays quiet")

// What is at the top of the screen
var top = Crown.Facts(camera: "FaceTime HD Camera", screen: "Built-in Retina Display")
expect(Crown.find(top) == .webcam, "a Mac with a camera in its edge")
top.island = 190
expect(Crown.find(top) == .island(width: 190, height: 24), "the same Mac with Gimbal's pill")
top.notch = 200
top.bar = 37
expect(Crown.find(top) == .notch(width: 200, height: 37), "a real notch wins from the pill")
expect(Crown.find(Crown.Facts(island: 190, ownScreen: false, camera: "FaceTime HD Camera", screen: "LG UltraFine")) == .away(name: "FaceTime HD Camera"), "a camera that is not above this screen")
expect(Crown.find(Crown.Facts(ownScreen: false, ownCamera: false, camera: "Studio Display Camera", screen: "Studio Display")) == .webcam, "a display with its own camera")
expect(Crown.find(Crown.Facts(ownScreen: false, ownCamera: false)) == .away(name: "The Camera"), "a camera without a name")
for one in [Crown.webcam, .notch(width: 200, height: 37), .island(width: 190, height: 24), .away(name: "Webcam")] {
    let mouth = one.mouth(900)
    expect(mouth.y < 450 && mouth.width >= 0 && (one.rest == nil) == (mouth.width == 0), "the paint has a place to come from")
}

// Color Scan
let copper = Tint(hex: "#D98A5B")!
expect(copper.hex == "D98A5B" && Tint(hex: "12345") == nil && Tint(hex: "GGGGGG") == nil, "reads and writes a color code")
expect(Tint(hex: "E0231C")!.name == "Red" && Tint(hex: "1F5FE0")!.name == "Blue", "knows the names of colors")
expect(copper.rgb == "rgb(217, 138, 91)" && Tint(hex: "FF0000")!.hsl == "hsl(0, 100%, 50%)" && Tint(hex: "808080")!.hsl == "hsl(0, 0%, 50%)", "writes the other codes")
for hex in ["D98A5B", "0A0B0C", "FFFFFF", "3A62C9"] {
    let one = Tint(hex: hex)!.hsv
    expect(Tint(h: one.h, s: one.s, v: one.v).hex == hex, "\(hex) survives the sliders")
}
expect(Tint(hex: "FFE11A")!.wantsWhite == false && Tint(hex: "15306E")!.wantsWhite, "letters can be read on every color")
/// A webcam with moods: its white balance and brightness keep moving.
struct FakeCam {
    var time = 0.0, curve = 0.0, red = 1.0, green = 1.0, blue = 1.0, shine = 1.0
    mutating func drift() {
        time += 0.066
        red = 0.92 + 0.22 * sin(time / 2.1)
        blue = 1.08 + 0.25 * cos(time / 1.7)
        shine = 0.86 + 0.12 * sin(time / 1.3)
    }
    func see(_ t: Tint, _ light: Double) -> Tint {
        func out(_ v: Double, _ gain: Double) -> Double {
            let l = min(1, Tint.linear(v) * light * gain * shine)
            return (curve == 0 ? Tint.screen(l) : pow(l, 1 / curve)) + roll(-0.006, 0.006)
        }
        return Tint(r: out(t.r, red), g: out(t.g, green), b: out(t.b, blue))
    }
}
let roomColors = (0..<Shot.wide * Shot.high).map { _ in Tint(r: roll(0.15, 0.55), g: roll(0.15, 0.5), b: roll(0.12, 0.42)) }
func roomShot(_ cam: inout FakeCam) -> Shot {
    cam.drift()
    let now = cam
    return Shot { c, r in now.see(roomColors[r * Shot.wide + c], 0.5) }
}
/// The thing in the middle, a hand below it, and paper around it that gets a little less light to the sides.
func heldShot(_ cam: inout FakeCam, _ thing: Tint, sheet: Bool) -> Shot {
    cam.drift()
    let now = cam, paper = Tint(hex: "F0F0F0")!, hand = Tint(hex: "C08060")!
    return Shot { c, r in
        if (5...10).contains(c) && (3...8).contains(r) { return now.see(thing, 0.8) }
        if (6...9).contains(c) && r > 8 { return now.see(hand, 0.7) }
        return sheet ? now.see(paper, 0.8 - abs(Double(c) - 7.5) * 0.008) : now.see(roomColors[r * Shot.wide + c], 0.5)
    }
}
var offPaper = 0.0, offBare = 0.0, offWorst = 0.0, scans = 0
for hex in ["C8281E", "F2B632", "2C8C6A", "3A62C9", "8E3FA8", "D98A5B", "222222", "808080", "E8B7C8", "14542A"] {
    for curve in [0.0, 2.2] {
        var cam = FakeCam()
        cam.curve = curve
        cam.time = Double(scans) * 1.7
        var eye = ScanWatcher(), state = ScanWatcher.State.room, bare = Tint(r: 0, g: 0, b: 0), done: Tint?
        for _ in 0..<60 { state = eye.look(roomShot(&cam)) }
        for _ in 0..<80 where done == nil {
            let shot = heldShot(&cam, Tint(hex: hex)!, sheet: true)
            state = eye.look(shot)
            bare = shot.middle
            if case .found(let one) = state { done = one }
        }
        expect(done != nil && eye.exact, "\(hex) is found on white paper")
        let off = (done ?? Tint(r: 0, g: 0, b: 0)).distance(Tint(hex: hex)!)
        offPaper += off
        offBare += bare.distance(Tint(hex: hex)!)
        offWorst = max(offWorst, off)
        scans += 1
    }
}
expect(offPaper / Double(scans) < 3.5 && offWorst < 9 && offBare > offPaper * 2, "a camera with moods still gives the right color (\(String(format: "%.1f off, worst %.1f, without paper %.1f", offPaper / Double(scans), offWorst, offBare / Double(scans))))")
var webcam = FakeCam(), watcher = ScanWatcher(), seenNow = ScanWatcher.State.room
for _ in 0..<60 { seenNow = watcher.look(roomShot(&webcam)) }
expect(seenNow == .waiting && watcher.knowsRoom, "a room is no color")
for _ in 0..<30 { seenNow = watcher.look(heldShot(&webcam, copper, sheet: false)) }
expect(seenNow == .noPaper, "asks for white paper")
watcher.rough = true
var guessed: Tint?
for _ in 0..<80 where guessed == nil { if case .found(let one) = watcher.look(heldShot(&webcam, copper, sheet: false)) { guessed = one } }
expect(guessed != nil && !watcher.exact, "scans without it when you want that, but says so")
watcher.again(after: guessed)
for _ in 0..<30 { seenNow = watcher.look(heldShot(&webcam, copper, sheet: false)) }
expect(seenNow == .takeAway, "the same scan does not count twice")
let onLens = Shot { _, _ in Tint(hex: "020202")! }
for _ in 0..<12 { _ = watcher.look(roomShot(&webcam)) }
expect(watcher.look(onLens) == .tooClose, "says when it is on the lens")

// The color sensor: slow, and it feels the room too.
struct FakeSensor {
    let red = Glow(x: 206, y: 106, z: 9), green = Glow(x: 180, y: 358, z: 60), blue = Glow(x: 90, y: 36, z: 474)
    var room = Glow(x: 60, y: 55, z: 22), now = Glow(x: 60, y: 55, z: 22), queue: [(Double, Glow)] = []
    /// How much of the light comes back: closer is more, and against the screen it is nothing.
    /// The part of the light in the room that gets in beside the thing.
    var beside = 0.15
    mutating func feel(_ lamp: SensorWatcher.Lamp, _ thing: Tint?, _ near: Double, _ t: Double) -> Glow {
        var light = room
        if let thing = thing {
            let r = Tint.linear(thing.r) * near, g = Tint.linear(thing.g) * near, b = Tint.linear(thing.b) * near
            light = room * beside
            if lamp == .white || lamp == .red { light = light + red * r }
            if lamp == .white || lamp == .green { light = light + green * g }
            if lamp == .white || lamp == .blue { light = light + blue * b }
        } else if lamp == .white { light = light + Glow(x: 30, y: 32, z: 34) }
        queue.append((t, light))
        // The real one tells everything 1.2 seconds later, and never exactly the same twice.
        while queue.count > 1, queue[1].0 <= t - 1.2 { queue.removeFirst() }
        now = queue[0].1 * roll(0.994, 1.006)
        return now
    }
}
func sensorScan(_ watcher: inout SensorWatcher, _ sensor: inout FakeSensor, _ t: inout Double, _ thing: Tint, near: Double = 1, for seconds: Double = 25, untilFar: Bool = false) -> SensorWatcher.State {
    let start = t
    var state = watcher.state
    while t - start < seconds {
        // First it comes closer, and the hand is never quite still.
        let part = min(1, (t - start) / 0.8), hand = near * part * (1 + 0.012 * sin(t * 3))
        state = watcher.look(sensor.feel(watcher.lamp, thing, hand, t), at: t)
        t += 0.05
        switch state {
        case .found, .learned, .failed: return state
        case .tooFar where untilFar: return state
        default: break
        }
    }
    return state
}
func sensorRest(_ watcher: inout SensorWatcher, _ sensor: inout FakeSensor, _ t: inout Double, _ seconds: Double) -> SensorWatcher.State {
    let end = t + seconds
    var state = watcher.state
    while t < end {
        state = watcher.look(sensor.feel(watcher.lamp, nil, 0, t), at: t)
        t += 0.05
    }
    return state
}
var feel = SensorWatcher(paper: nil), fake = FakeSensor(), at = 100.0
expect(sensorRest(&feel, &fake, &at, 6) == .waiting, "the sensor knows the room")
let sheetWhite = Tint(r: Tint.screen(PaperLamp.paper), g: Tint.screen(PaperLamp.paper), b: Tint.screen(PaperLamp.paper))
if case .learned(let lamp) = sensorScan(&feel, &fake, &at, sheetWhite) {
    expect(abs(lamp.green.y / (358 * PaperLamp.paper) - 1) < 0.06, "the sensor learns white paper")
} else { expect(false, "the sensor learns white paper") }
var offSensor = 0.0, worstSensor = 0.0
for hex in ["C8281E", "F2B632", "2C8C6A", "3A62C9", "8E3FA8", "D98A5B", "222222", "808080", "E8B7C8", "14542A", "F0F0F0"] {
    // Another lamp in the room every time.
    // Not one that looks just like what was held up: no sensor can tell those two apart.
    let before = feel.looks[.white] ?? fake.room
    repeat { fake.room = Glow(x: roll(5, 160), y: roll(5, 150), z: roll(3, 120)) } while abs((fake.room.y + 32) / before.y - 1) < 0.4 && Glow(x: fake.room.x + 30, y: fake.room.y + 32, z: fake.room.z + 34).shadeAway(before) < 0.05
    feel.again()
    expect(sensorRest(&feel, &fake, &at, 9) == .waiting, "ready for \(hex)")
    if case .found(let one) = sensorScan(&feel, &fake, &at, Tint(hex: hex)!) {
        let off = one.distance(Tint(hex: hex)!)
        offSensor += off / 11
        worstSensor = max(worstSensor, off)
    } else { expect(false, "the sensor finds \(hex)") }
}
expect(offSensor < 2.5 && worstSensor < 6, "the sensor gives the right color in every light (\(String(format: "%.1f off, worst %.1f", offSensor, worstSensor)))")
feel.again()
expect(sensorScan(&feel, &fake, &at, Tint(hex: "F0F0F0")!, for: 8) == .takeAway, "the sensor waits until it is gone")
// Now and then a thing gives exactly the light of the empty room, and nothing can tell those two apart. So twelve rooms, and one may be that.
var fooled = 0
for _ in 0..<12 {
    var swapped = SensorWatcher(paper: feel.paper), place = FakeSensor()
    place.room = Glow(x: roll(5, 160), y: roll(5, 150), z: roll(3, 120))
    _ = sensorRest(&swapped, &place, &at, 6)
    _ = sensorScan(&swapped, &place, &at, Tint(hex: "F0F0F0")!)
    swapped.again()
    _ = sensorScan(&swapped, &place, &at, Tint(hex: "F0F0F0")!, for: 8)
    if sensorScan(&swapped, &place, &at, copper, for: 8) != .takeAway { fooled += 1 }
}
expect(fooled <= 1, "another thing is not a new lamp (\(fooled) of 12)")
// Too far away: half of the room gets in beside it, and little light comes back.
let knownPaper = feel.paper
var distant = SensorWatcher(paper: knownPaper), dim = FakeSensor()
dim.beside = 0.7
_ = sensorRest(&distant, &dim, &at, 6)
expect(sensorScan(&distant, &dim, &at, copper, near: 0.15, untilFar: true) == .tooFar, "asks to come closer when the room gets in beside it")
if case .found = sensorScan(&distant, &dim, &at, copper, near: 0.15) { expect(false, "gives no color while it stays too far away") } else { expect(true, "gives no color while it stays too far away") }
dim.beside = 0.32
if case .found(let one) = sensorScan(&distant, &dim, &at, copper) { expect(one.distance(copper) < 6 && !distant.doubtful, "the right color once it is closer") } else { expect(false, "the right color once it is closer") }
// Closer at any moment, also right when the screen is dark: far and close may never be mixed.
// Not in the very last second: the sensor tells everything 1.2 seconds late, so that scan was over already.
var mixed = 0
for i in 0..<24 {
    distant = SensorWatcher(paper: knownPaper)
    dim.beside = 0.36
    _ = sensorRest(&distant, &dim, &at, 6)
    if case .found = sensorScan(&distant, &dim, &at, copper, near: 0.5, for: 1.6 + Double(i) * 0.12) { continue }
    dim.beside = 0.1
    if case .found(let one) = sensorScan(&distant, &dim, &at, copper), one.distance(copper) > 9 { mixed += 1 }
}
expect(mixed == 0, "never mixes far and close when you move in the dark (\(mixed) of 24)")
distant = SensorWatcher(paper: knownPaper)
_ = sensorRest(&distant, &dim, &at, 6)
dim.beside = 0.7
_ = sensorScan(&distant, &dim, &at, copper, near: 0.15, untilFar: true)
expect(sensorRest(&distant, &dim, &at, 9) == .waiting, "taken away after too far, it waits for the next one")
distant.goOn()
if case .found = sensorScan(&distant, &dim, &at, copper, near: 0.15) { expect(distant.doubtful, "measured anyway, it says that it is only about right") } else { expect(false, "measures anyway when you want that") }
distant = SensorWatcher(paper: nil)
_ = sensorRest(&distant, &dim, &at, 6)
expect(sensorScan(&distant, &dim, &at, sheetWhite, near: 0.3, untilFar: true) == .tooFar, "never learns white paper from too far away")
// What a real MacBook felt: the light of the empty room, and what was left of it in the dark.
for (room, dark, close) in [(42.4, 13.8, true), (45.4, 13.4, true), (47.0, 13.0, true), (46.4, 13.8, true), (5.7, 0.3, true), (14.5, 11.4, false), (14.5, 11.2, false), (14.9, 8.8, false), (19.5, 13.2, false), (18.4, 9.6, false)] {
    expect((dark / room <= SensorWatcher.most) == close, "a real scan with \(dark) of \(room) left is \(close ? "good" : "too far away")")
}
var wrongPaper = SensorWatcher(paper: nil)
_ = sensorRest(&wrongPaper, &fake, &at, 6)
expect(sensorScan(&wrongPaper, &fake, &at, Tint(hex: "C8281E")!) == .failed, "red paper is no white paper")
expect(!Lamp.nightIsOn([1, 0, 1, 0]) && Lamp.nightIsOn([1, 1, 1, 0]) && !Lamp.nightIsOn([]), "knows when Night Shift is really on")
expect(Crown.ownCamera(transport: 0x7573_6220, name: "FaceTime HD Camera (Built-in)", model: "UVC Camera VendorID_1452 ProductID_34068")
    && Crown.ownCamera(transport: 0x626C_746E, name: "FaceTime HD Camera", model: "Apple") && !Crown.ownCamera(transport: 0x7573_6220, name: "HD Pro Webcam C920", model: "UVC Camera VendorID_1133 ProductID_2093")
    && !Crown.ownCamera(transport: 0x7573_6220, name: "FaceTime HD Camera (Display)", model: "UVC Camera VendorID_1452 ProductID_4354"), "knows the camera of the Mac itself")
let agreed = ScanWatcher.agree([Tint(hex: "C8281E")!, Tint(hex: "C62A20")!, Tint(hex: "4060D0")!])
expect(agreed.tint.distance(Tint(hex: "C7291F")!) < 2 && agreed.apart > 30, "two good scans beat a bad one")
var book = ScanBook()
let first = book.add("C8281E")
_ = book.add("3A62C9")
_ = book.add("C8281E")
expect(book.entries.map { $0.hex } == ["C8281E", "3A62C9"] && first.hex == "C8281E", "a color is in the history once")
book.replace(book.entries[1].id, with: "2C8C6A")
expect(book.entries.map { $0.hex } == ["C8281E", "2C8C6A"], "a better scan takes its place")
for i in 0..<90 { _ = book.add(String(format: "%06X", i)) }
expect(book.entries.count == ScanBook.most, "the history has an end")
expect(ColorSite.colorHexa.link("AB12CD").absoluteString == "https://www.colorhexa.com/ab12cd", "links to a page of the color")

// Ready made drawings
expect(ShapeLibrary.all.filter { $0.isLetter }.count == 26 && Set(ShapeLibrary.all.map { $0.name }).count == ShapeLibrary.all.count, "every letter is there")
let alphabet = ShapeLibrary.all.filter { $0.isLetter }.map { PadShape(name: $0.name, samples: [$0.points], action: PadAction(.spotlight)) }
let letters = Recognizer.templates(alphabet)
var rightOnes = 0, tried = 0
for one in alphabet {
    for _ in 0..<12 {
        let a = roll(-0.14, 0.14), big = roll(0.4, 1), wide = roll(0.8, 1.25)
        let line = one.samples[0].map { p -> Pt in
            let x = (p.x - 0.5) * wide * big, y = (p.y - 0.5) * big
            return Pt(x: 0.5 + x * cos(a) - y * sin(a) + roll(-0.006, 0.006), y: 0.5 + x * sin(a) + y * cos(a) + roll(-0.006, 0.006))
        }
        tried += 1
        if Recognizer.match(line, letters, strictness: 0.5, closest: true)?.shape.name == one.name { rightOnes += 1 }
    }
}
expect(Double(rightOnes) / Double(tried) > 0.95, "reads drawn letters (\(rightOnes) of \(tried))")
let morph = Recognizer.pair(alphabet[2].samples[0], alphabet[0].samples[0])
expect(morph.from.count == morph.to.count && morph.from.count > 20, "one drawing can turn into another")
expect(PadAction(.open, "/Applications/Claude.app").title.contains("Claude"), "a drawing says which app it opens")

// Your music app, light and dark
var taste = Config()
expect(taste.players.forTrackpad == .auto && taste.players.forCards == .auto, "nothing chosen follows what plays")
taste.players.everywhere = .spotify
taste.players.cards = .music
expect(taste.players.forTrackpad == .spotify && taste.players.forCards == .music, "one choice for everything, and one for a part")
expect(PadAction(.nextTrack, "spotify").title.contains("Spotify"), "a button says which app it is for")
for choice in PlayerChoice.allCases where choice != .auto {
    for press in [Media.Press.toggle, .next, .back] {
        guard let words = Media.words(press, choice), let id = choice.app, NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) != nil else { continue }
        var wrong: NSDictionary?
        let script = NSAppleScript(source: "tell application id \"\(id)\"\n\(words)\nend tell")
        expect(script?.compileAndReturnError(&wrong) == true, "\(choice.title) understands \(press): \(wrong?[NSAppleScript.errorMessage] ?? "")")
    }
}
taste.skin = Skin(mode: .light)
taste.skins["dock"] = Skin(mode: .color, hex: "102030")
expect(taste.skin(of: .files).mode == .light && taste.skin(of: .dock).paint != nil && taste.skin(of: .dock).needsWhite, "every part can have its own look")
if let data = try? Store.encode(taste) { expect(Store.decode(data) == taste, "those choices survive saving") }
expect(Config().skin.mode == .dark, "Gimbal is dark until you choose something else")

// Widgets on the map
let spot = WidgetSettings.settled(2000, -40, .small, snap: true, width: 1440, height: 900, bar: 25)
expect(spot.x == 1440 - GadgetSize.small.width - 8 && spot.y == 33, "a widget stays on the screen")
let grid = WidgetSettings.settled(131, 149, .small, snap: true, width: 1440, height: 900, bar: 25)
expect(grid.x == 128 && grid.y == 152, "a widget lines up")

// The tutorials
do {
    let guides = try Guides.read(guideData)
    expect(Part.allCases.allSatisfy { part in guides.contains { $0.id == part.rawValue } }, "every app has a tutorial")
    expect(guides.first?.id == "start" && guides.count == Part.allCases.count + 1, "there is one tutorial for Gimbal itself")
    expect(guides.allSatisfy { $0.steps.count >= 3 && !$0.tips.isEmpty && !$0.help.isEmpty }, "every tutorial has steps, tips and answers")
    let every = guides.flatMap { g in g.steps.map { $0.line } + g.tips.map { $0.line } + g.help.map { $0.line } + g.steps.flatMap { $0.scene.compactMap { $0.t } } }
    expect(every.allSatisfy { !Guides.words($0, Config()).contains("{") }, "a tutorial names your own keys")
    expect(!every.contains { $0.contains("Ctrl") || $0.contains("taskbar") }, "no words about Windows on a Mac")
    expect(Guides.words("Press {clip}.", Config()) == "Press \u{21E7}\u{2318}V.", "the shortcut of the clipboard is in its tutorial")
    expect(guides.allSatisfy { $0.steps.allSatisfy { $0.scene.count > 5 && $0.scene.allSatisfy { ["b", "t", "p"].contains($0.k) } } }, "every step has a moving picture")
    let glide = try JSONDecoder().decode(Piece.Num.self, from: Data("[[0,10],[0.5,20],[1,0]]".utf8))
    expect(glide.value(0) == 10 && glide.value(0.25) == 15 && glide.value(0.5) == 20 && glide.value(1) == 0, "the pictures glide")
} catch {
    expect(false, "the tutorials can be read: \(error)")
}

// News and feedback
expect(News.newest?.version == (try? String(contentsOfFile: "VERSION", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines), "this version has its news")
let mail = Feedback.link(.idea, "More & more + #1", "a=b\n&title=x", details: "Gimbal 1")?.absoluteString ?? ""
expect(mail.hasPrefix("https://github.com/apple-Intelligencefan/Gimbal/issues/new?title=Idea%3A%20More%20%26%20more%20%2B%20%231&body=a%3Db%0A%26title%3Dx"), "feedback arrives the way you wrote it")

// Names
var names = NamePlan()
names.find = "img"
names.replace = "Rocket"
expect(names.names(["IMG_1.JPG", ".img", "img"]) == ["Rocket_1.JPG", ".Rocket", "Rocket"], "find and replace in names")
names = NamePlan()
names.number = true
names.letters = .lower
names.before = "Trip "
expect(names.names(["A.png", "B.tar.gz"]) == ["Trip a 01.png", "Trip b.tar 02.gz"], "numbers names")
let tiles = Tiles.lay([50, 30, 10, 5, 5], in: CGRect(x: 0, y: 0, width: 200, height: 100))
expect(tiles.count == 5 && abs(tiles.reduce(0) { $0 + $1.width * $1.height } - 20000) < 1, "tiles fill the whole space")
expect(abs(tiles[0].width * tiles[0].height - 10000) < 1, "half of the space is half of the tiles")

// Real files, in a new folder that only this test uses
func wait(_ what: String, _ done: () -> Bool) {
    let end = Date().addingTimeInterval(20)
    while !done() && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    expect(done(), what)
}
let disk = FileManager.default
let lab = disk.temporaryDirectory.appendingPathComponent("gimbal-checks-\(UUID().uuidString)").resolvingSymlinksInPath()
let sub = lab.appendingPathComponent("Sub")
func make(_ name: String, _ text: String) -> URL {
    let url = lab.appendingPathComponent(name)
    try? Data(text.utf8).write(to: url)
    return url
}
func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }
try disk.createDirectory(at: sub, withIntermediateDirectories: true)
let jobs = FileJobs.shared
let one = make("one.txt", "1"), two = make("two.txt", "2")
_ = make("Sub/one.txt", "old")
jobs.bring([one], to: sub, move: false)
wait("a copy gets a free name") { jobs.busy == nil && text(sub.appendingPathComponent("one 2.txt")) == "1" }
expect(text(sub.appendingPathComponent("one.txt")) == "old" && text(one) == "1", "a copy never writes over a file")
jobs.bring([two], to: sub, move: true)
wait("a file moves") { jobs.busy == nil && text(sub.appendingPathComponent("two.txt")) == "2" && !disk.fileExists(atPath: two.path) }
jobs.undo {}
wait("a move can be undone") { jobs.busy == nil && text(two) == "2" }
jobs.bring([sub], to: sub, move: true)
wait("a folder cannot go inside itself") { jobs.busy == nil && disk.fileExists(atPath: sub.path) }
jobs.rename(one, to: "two.txt")
expect(text(one) == "1" && text(two) == "2", "a new name never writes over a file")
jobs.rename(one, to: "bad/name")
expect(text(one) == "1", "refuses a bad name")
jobs.renameAll([(one, "two.txt"), (two, "one.txt")]) {}
wait("names can trade places") { jobs.busy == nil && text(one) == "2" && text(two) == "1" }
jobs.undo {}
wait("and back again") { jobs.busy == nil && text(one) == "1" && text(two) == "2" }

let long = String(repeating: "gimbal", count: 20_000)
_ = make("twin a.bin", long)
_ = make("Sub/twin b.bin", long)
_ = make("same size.bin", String(long.dropLast()) + "x")
var twins: [[FileItem]]?
Walker.twins(lab, stop: StopSign(), news: { _ in }, done: { twins = $0 })
wait("finds copies") { twins != nil }
expect(twins?.count == 1 && Set(twins?.first?.map { $0.name } ?? []) == ["twin a.bin", "twin b.bin"], "and only real copies: \(twins?.map { $0.map { $0.name } } ?? [])")
expect(Walker.size(of: lab, stop: StopSign()) >= 360_000, "counts a folder")
var hits: [FileItem] = []
var ended = false
Walker.search(lab, for: "twin", hidden: false, stop: StopSign()) { found, done in
    hits += found
    ended = ended || done
}
wait("search ends") { ended }
expect(hits.count == 2, "search looks in folders below: \(hits.count)")

// Cargo: what files are for
signal(SIGPIPE, SIG_IGN)
let atlas = Atlas(home: "/Users/sam", appName: { ["com.spotify.client": "Spotify", "com.apple.Safari": "Safari"][$0] })
func verdict(_ path: String, folder: Bool = false) -> Verdict { atlas.about(path, isFolder: folder).verdict }
expect(atlas.about("/Users/sam/Library/Caches/com.spotify.client", isFolder: true) == Purpose("Copies that Spotify keeps to be faster.", .remake), "knows whose cache it is")
expect(atlas.about("/Users/sam/Library/Application Support/Spotify", isFolder: true).line == "What Spotify remembers.", "knows an app by its name")
expect(verdict("/Users/sam/Library/Preferences/com.apple.finder.plist") == .system, "leaves Apple's settings alone")
expect(verdict("/Users/sam/Downloads/Thing.dmg") == .leftover && verdict("/Users/sam/Downloads/Thing.pdf") == .yours, "an installer is a leftover, a document is yours")
expect(verdict("/Users/sam/rocket/node_modules", folder: true) == .remake && verdict("/Users/sam/rocket/node_modules/a/b.js") == .remake, "building blocks come back")
expect(verdict("/Users/sam/rocket/.git", folder: true) == .important && verdict("/Users/sam/.ssh/id_rsa") == .important, "keys and history are important")
expect(verdict("/Users/sam/.claude/skills/sky/SKILL.md") == .claude && verdict("/Users/sam/.claude/projects/-Users-sam/x.jsonl") == .claude && verdict("/Users/sam/rocket/CLAUDE.md") == .claude, "knows Claude's files")
expect(verdict("/Users/sam/.claude/shell-snapshots/a.sh") == .remake, "and which of those come back")
expect(verdict("/System/Library/x.log") == .system && verdict("/usr/bin/perl") == .system, "a log of macOS is still macOS")
expect(atlas.about("/Users/sam/.claude/projects/-Users-sam-Projects-rocket", isFolder: true).line == "The chats in Projects rocket.", "reads the name of a chat folder")
expect(Atlas(home: "/var/x").short("/private/var/x/a") == "~/a" && atlas.mustStay("/private/etc/hosts") != nil, "knows the second name of a folder")
for (place, purpose) in Atlas.places { expect(purpose.line.hasSuffix(".") && purpose.line.count < 110, "\(place) has one good line") }

// What may never go
for path in ["/", "/System/Library", "/Library/Fonts", "/usr/local/bin/x", "/Users/sam", "/Users/sam/Library", "/Users/sam/Library/Caches", "/Users/sam/Library/Keychains/login.keychain-db", "/Users/sam/Documents", "/Users/sam/Documents/", "/Users/sam/.claude", "/Users/sam/.claude/projects", "/Users/sam/.ssh", "/Users/other/file", "/Applications", "/Applications/Safari.app", "/Applications/Utilities/Terminal.app", "/Applications/Thing.app/Contents", "/Users/sam/Documents/../Library", "/Users/sam/Library/Preferences/com.apple.finder.plist", "/Volumes/Disk"] {
    expect(atlas.mustStay(path) != nil, "\(path) stays")
}
for path in ["/Users/sam/Documents/a.txt", "/Users/sam/Downloads/Thing.dmg", "/Users/sam/Library/Caches/com.spotify.client", "/Applications/Thing.app", "/Users/sam/rocket", "/Users/sam/Library/Developer/Xcode/DerivedData", "/Volumes/Disk/old.zip", "/Users/sam/.claude/plans/a.md"] {
    expect(atlas.mustStay(path) == nil, "\(path) may go: \(atlas.mustStay(path) ?? "")")
}
var kept = CargoNotes()
kept.kept = ["~/Documents/School"]
expect(kept.keeps("~/Documents/School/a.txt") && kept.keeps("~/Documents") && !kept.keeps("~/Documents/Schoolbook") && !kept.keeps("~/Downloads"), "Keep holds what is inside and around it")

// The slow glide
var glide = Sweep(start: 3, count: 10, before: [0])
for _ in 0..<10 { glide.move(0.25) }
expect(glide.row == 6 && glide.rows { _ in true } == IndexSet([0, 3, 4, 5, 6]), "glides down and keeps what was chosen: \(glide.row)")
expect(glide.rows { $0 != 5 } == IndexSet([0, 3, 4, 6]), "steps over what has to stay")
glide.move(-100)
expect(glide.row == 0 && glide.rows { _ in true } == IndexSet(0...3), "goes up as well, and stops at the top")
glide.move(1000)
expect(glide.isAtEnd && glide.rows { _ in true }.count == 8, "and stops at the end")
var lose = Sweep(start: 2, count: 10, before: IndexSet(0...6))
lose.move(2)
expect(lose.rows { _ in true } == [0, 1, 5, 6], "starting on a chosen row takes rows away")
expect(Sweep.boost(10) == 1 && Sweep.boost(120) == 2 && Sweep.boost(9999) == 4, "pulling further goes faster")
var quick = 1.0
for _ in 0..<30 { quick = Sweep.step(quick, faster: true) }
expect(quick == 80, "the speed goes all the way up")
for _ in 0..<30 { quick = Sweep.step(quick, faster: false) }
expect(quick == 1, "and all the way down: \(quick)")

// A real pack, there and back
let old_ = lab.appendingPathComponent("old/sam"), fresh_ = lab.appendingPathComponent("new/kim"), stick = lab.appendingPathComponent("stick")
func put(_ base: URL, _ name: String, _ text: String) {
    let url = base.appendingPathComponent(name)
    try? disk.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data(text.utf8).write(to: url)
}
try disk.createDirectory(at: stick, withIntermediateDirectories: true)
let chats = Unpacker.code(old_.path)
put(old_, ".claude/projects/\(chats)/one.jsonl", "chat")
put(old_, ".claude/projects/\(chats)-rocket/two.jsonl", "chat two")
put(old_, "Documents/a b.txt", "from the old one")
put(old_, "Documents/same.txt", "same")
put(old_, "Documents/only old.txt", "x")
put(old_, "Documents/run.sh", "#!/bin/sh\n")
try disk.setAttributes([.posixPermissions: 0o755], ofItemAtPath: old_.appendingPathComponent("Documents/run.sh").path)
try disk.createSymbolicLink(atPath: old_.appendingPathComponent("Documents/link").path, withDestinationPath: "a b.txt")
put(fresh_, "Documents/a b.txt", "from the new one")
put(fresh_, "Documents/same.txt", "same")
var manifest = Manifest(home: old_.path, chip: "x86_64", system: "test", gimbal: "1")
let papers = Crate(id: 1, title: "Documents", group: .folder, place: "~/Documents", inside: "Documents", file: "001.tar")
let talk = Crate(id: 2, title: "Chats", group: .claude, place: "~/.claude/projects", inside: ".claude/projects", file: "002.tar")
for crate in [papers, talk] {
    manifest.crates.append(try Packer.fill(crate, from: .here(old_, crate.inside, without: []), in: stick, stop: StopSign(), news: { _ in }))
}
try manifest.write(stick)
let back = Manifest.read(stick)
expect(back?.crates == manifest.crates && back?.crates.allSatisfy { $0.sha256.count == 64 && $0.bytes > 0 && $0.note == nil } == true, "a pack reads back")
let one_ = try Unpacker.land(manifest.crates[0], from: stick, manifest: manifest, home: fresh_, stop: StopSign())
expect(one_ == Landing(new: 3, same: 1, beside: 1), "new, same and different files: \(one_)")
expect(text(fresh_.appendingPathComponent("Documents/a b.txt")) == "from the new one" && text(fresh_.appendingPathComponent("Documents/a b (From Old Mac).txt")) == "from the old one", "both versions are there")
expect((try? disk.destinationOfSymbolicLink(atPath: fresh_.appendingPathComponent("Documents/link").path)) == "a b.txt" && disk.isExecutableFile(atPath: fresh_.appendingPathComponent("Documents/run.sh").path), "links and rights survive")
let two_ = try Unpacker.land(manifest.crates[0], from: stick, manifest: manifest, home: fresh_, stop: StopSign())
expect(two_.new == 0 && two_.beside == 0 && two_.trouble.isEmpty, "a second time changes nothing: \(two_)")
_ = try Unpacker.land(manifest.crates[1], from: stick, manifest: manifest, home: fresh_, stop: StopSign())
expect(text(fresh_.appendingPathComponent(".claude/projects/\(Unpacker.code(fresh_.path))-rocket/two.jsonl")) == "chat two", "chats follow you to another user name")
expect(((try? disk.contentsOfDirectory(atPath: fresh_.appendingPathComponent("Library/Caches/local.gimbal.cargo").path)) ?? []).isEmpty, "nothing is left behind while unpacking")
if let edit = try? FileHandle(forWritingTo: stick.appendingPathComponent("001.tar")) {
    try edit.seek(toOffset: 700)
    edit.write(Data("!".utf8))
    try edit.close()
}
expect((try? Unpacker.land(manifest.crates[0], from: stick, manifest: manifest, home: lab.appendingPathComponent("third"), stop: StopSign())) == nil, "a damaged pack is refused")
expect(!disk.fileExists(atPath: lab.appendingPathComponent("third/Documents").path), "and nothing of it is copied")
for (place, inside, file) in [("/etc/hosts", "x", "x"), ("~/../x", "x", "x"), ("~/a", "../x", "x"), ("~/a", "/x", "x"), ("~/a", "x", "../x"), ("~", "x", "x"), ("/Applications/a/b.app", "x", "x"), ("/Applications/../b.app", "x", "x"), ("~/", "x", "x")] {
    expect(!Crate(id: 1, title: "", group: .kept, place: place, inside: inside, file: file).isSound, "refuses \(place) from \(inside) in \(file)")
}
expect(Crate(id: 1, title: "", group: .kept, place: "/Applications/Season Sound.app", inside: "Season Sound.app", file: "1.tar").isSound, "an app is fine")

// Claude's script, here
let script = URL(fileURLWithPath: "packaging/claude-made.pl")
let made = ClaudeMade.read("project\t/Users/sam/rocket\t3\t900\t1000\tbuild.sh\tRocket Clock\nfile\t/Users/sam/rocket/a.txt\t5\t1000\t/Users/sam/rocket\nfile\t/Users/sam/b.sh\t7\t1000\t-\napp\tnl.sam.rocket\t/Users/sam/rocket\n", far: false)
expect(made.projects.first?.make == "build.sh" && made.projects.first?.made.count == 1 && made.projects.first?.apps == ["nl.sam.rocket"] && made.loose.first?.bytes == 7, "reads what Claude made")
expect(ClaudeMade.ask(host: nil, apps: ["nl.sam.rocket"], script: script) != nil, "the script runs on this Mac")
if case .program(let program, let words, let list)? = ClaudeMade.packing(["a b"], host: nil, keys: false, script: script) {
    expect(program == "/usr/bin/perl" && words.last == "--pack" && list == Data("a b\n".utf8), "asks for a pack")
}
let empty = Crate(id: 3, title: "Nothing", group: .made, place: "~/no", inside: "no", file: "003.tar")
expect((try? Packer.fill(empty, from: .here(old_, "not there", without: []), in: stick, stop: StopSign(), news: { _ in })) == nil && !disk.fileExists(atPath: stick.appendingPathComponent("003.tar").path), "something that is not there is no crate")
let again = Again.script("Rocket's Clock", in: "/Users/sam/it's here", make: "build.sh") ?? ""
expect(again.contains("cd '/Users/sam/it'\\''s here'") && again.contains("bash build.sh $more"), "names with a quote are safe in Terminal")
expect(Again.script("x", in: "/", make: "unknown") == nil, "only runs what it knows")
expect(papers.fits("arm64") && !Crate(id: 1, title: "", group: .made, place: "~/a", inside: "a", file: "a", chips: ["x86_64"]).fits("arm64"), "knows which app fits the chip")
let me = AppInfo(URL(fileURLWithPath: "/System/Applications/Calculator.app"))
expect(me?.chips.contains("x86_64") == true && me?.isHomemade == false, "sees the chips of an app: \(me?.chips ?? [])")

// A survey of real files
put(lab, "home/Library/Caches/com.spotify.client/a/b.bin", String(repeating: "x", count: 300_000))
put(lab, "home/Downloads/Thing.dmg", String(repeating: "x", count: 90_000))
put(lab, "home/Documents/keep.txt", String(repeating: "x", count: 50_000))
// The folder for temporary files has two names on a Mac. Cargo looks with the real one.
let house = (try? lab.appendingPathComponent("home").resourceValues(forKeys: [.canonicalPathKey]))?.canonicalPath ?? lab.appendingPathComponent("home").path
let walked = Scan.survey([URL(fileURLWithPath: house)], atlas: Atlas(home: house), stop: StopSign(), news: { _ in })
expect(walked.files == 3 && Set(walked.back.map { $0.name }) == ["com.spotify.client", "Thing.dmg"], "finds what may go: \(walked.back.map { $0.name }) of \(walked.files) in \(house)")
expect((walked.totals[.yours] ?? 0) >= 50_000 && (walked.totals[.remake] ?? 0) >= 300_000 && (walked.back.first?.size ?? 0) >= 300_000, "and adds it up")
try? disk.removeItem(at: lab)

// Updates
let news = UpdateState.read("state=waiting\nversion=1.2.3\ntime=1000\nnotes=New = better\n")
expect(news.phase == .waiting && news.version == "1.2.3" && news.notes == "New = better", "reads what the updater wrote")
expect(UpdateState.read("state=building\ntime=1000").busy == false, "an old, stopped update is not busy")

print("  \(checks - failures) of \(checks) checks passed, \(right) of \(total) sloppy shapes recognized")
exit(failures == 0 ? 0 : 1)
