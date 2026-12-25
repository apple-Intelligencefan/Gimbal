import Foundation

/// What the color sensor feels: light in the three figures of the eye.
struct Glow: Codable, Equatable {
    var x: Double
    var y: Double
    var z: Double

    static func + (a: Glow, b: Glow) -> Glow { Glow(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    static func - (a: Glow, b: Glow) -> Glow { Glow(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    static func * (a: Glow, k: Double) -> Glow { Glow(x: a.x * k, y: a.y * k, z: a.z * k) }

    /// Which color the light has, no matter how much there is.
    func shadeAway(_ o: Glow) -> Double {
        let a = max(0.01, x + y + z), b = max(0.01, o.x + o.y + o.z)
        return max(abs(x / a - o.x / b), abs(y / a - o.y / b))
    }

    static func mean(_ all: [Glow]) -> Glow { all.isEmpty ? Glow(x: 0, y: 0, z: 0) : all.reduce(Glow(x: 0, y: 0, z: 0), +) * (1 / Double(all.count)) }
}

/// What white paper sends back of the red, green and blue light of this very screen. Learned once.
/// The sensor and the screen of a Mac stay the same, so this stays right.
struct PaperLamp: Codable, Equatable {
    var red: Glow
    var green: Glow
    var blue: Glow
    var at = Date()

    /// Paper sends back a little less than all light.
    static let paper = 0.86

    init(red: Glow, green: Glow, blue: Glow) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Five looks at the same sheet. Nothing when it moved too much, or was no white paper.
    init?(white: Glow, black: Glow, red: Glow, green: Glow, blue: Glow) {
        let all = white - black, r = red - black, g = green - black, b = blue - black
        guard all.y > 15, r.x > 0, g.y > 0, b.z > 0 else { return nil }
        // The paper moves a little between the colors. Together they are white again, and that tells how much.
        guard let fit = PaperLamp.solve(r, g, b, all), [fit.0, fit.1, fit.2].allSatisfy({ $0 > 0.6 && $0 < 1.6 }) else { return nil }
        self.init(red: r * fit.0, green: g * fit.1, blue: b * fit.2)
        // Colored paper sends back one of the three far less than the others. White is close to daylight on this screen.
        let sum = all.x + all.y + all.z
        guard abs(all.x / sum - 0.3127) < 0.07, abs(all.y / sum - 0.329) < 0.07 else { return nil }
    }

    /// How much of each makes that light.
    static func solve(_ a: Glow, _ b: Glow, _ c: Glow, _ light: Glow) -> (Double, Double, Double)? {
        func det(_ p: Glow, _ q: Glow, _ r: Glow) -> Double {
            p.x * (q.y * r.z - r.y * q.z) - q.x * (p.y * r.z - r.y * p.z) + r.x * (p.y * q.z - q.y * p.z)
        }
        let whole = det(a, b, c), size = max(a.x, a.y, a.z) * max(b.x, b.y, b.z) * max(c.x, c.y, c.z)
        guard size > 0, abs(whole) > size * 0.02 else { return nil }
        return (det(light, b, c) / whole, det(a, light, c) / whole, det(a, b, light) / whole)
    }

    /// The color of a thing, from the light that it sends back. The screen shows plain red, green and blue, so the answer is in those too.
    func tint(_ light: Glow) -> Tint {
        guard let part = PaperLamp.solve(red, green, blue, light) else { return Tint(r: 0, g: 0, b: 0) }
        func one(_ v: Double) -> Double { Tint.screen(min(1, max(0, v * PaperLamp.paper))) }
        return Tint(r: one(part.0), g: one(part.1), b: one(part.2))
    }

    static var file: URL { Store.shared("colors-paper.json") }
    static func load(_ url: URL = file) -> PaperLamp? { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(PaperLamp.self, from: $0) } }
    func save(_ url: URL = file) {
        guard let data = try? Store.encode(self) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// Scans with the color sensor. The screen is the lamp: white, then dark for a moment, and the difference is what the thing sends back.
/// So a lamp or the sun in the room does not count. The sensor needs about two seconds to settle after every change.
struct SensorWatcher {
    enum Lamp: String, Equatable { case white, black, red, green, blue }
    enum State: Equatable {
        case room
        case waiting
        case takeAway
        case tooClose
        /// The light of the room gets in beside it, so the color would be wrong.
        case tooFar
        case holding(Double)
        case found(Tint)
        case learned(PaperLamp)
        /// The paper was no white paper, or it moved.
        case failed
    }

    /// What the screen has to show now.
    private(set) var lamp = Lamp.white
    private(set) var state = State.room
    /// The light at every step of the last scan, for when something is off.
    private(set) var looks: [Lamp: Glow] = [:]
    private(set) var base: Glow?
    /// Nothing yet means that it learns white paper.
    var paper: PaperLamp?

    private enum Phase { case settle, wait, measure }
    private var phase = Phase.settle
    private var since: Double?
    private var recent: [(t: Double, glow: Glow)] = []
    private var there: [Glow] = []
    private var thereSince = 0.0
    private var mustGo = false
    private var goneSince: Double?
    private var emptySince: Double?
    /// The light when it was too far away. The next try starts when that changes.
    private var farLook: Glow?
    private var farSince = 0.0
    /// Measure it anyway: for something too small to cover the sensor.
    private(set) var anyway = false
    /// That is how the last one was measured, so its color is only about right.
    private(set) var doubtful = false

    /// White paper in the hand leaves about a third of the light of the room. Too far away it was half and more, and every scan another color.
    static let most = 0.4

    init(paper: PaperLamp?) { self.paper = paper }

    /// The steps after white. White once more at the end tells if you moved meanwhile.
    private var steps: [Lamp] { paper == nil ? [.black, .red, .green, .blue] : [.black, .white] }

    mutating func look(_ glow: Glow, at t: Double) -> State {
        recent.append((t, glow))
        recent.removeAll { t - $0.t > 3 }
        guard let start = since else {
            since = t
            return state
        }
        switch phase {
        case .settle:
            guard let calm = settled(t, start, least: 2.2, most: 5) else { return state }
            if base == nil { base = calm }
            phase = .wait
            if farLook != nil {
                farLook = calm
                farSince = t
                state = .tooFar
            } else {
                state = mustGo ? .takeAway : .waiting
            }
        case .wait: wait(glow, t)
        case .measure: measure(t, start)
        }
        return state
    }

    private mutating func wait(_ glow: Glow, _ t: Double) {
        guard let room = base else { return }
        let here = abs(glow.y - room.y) > max(5, room.y * 0.12) || glow.shadeAway(room) > 0.025
        if mustGo {
            // Somebody may have switched a lamp on meanwhile. Then the old light never comes back, but the thing is gone all the same.
            let held = looks[.white] ?? room
            let other = abs(glow.y - held.y) > max(5, held.y * 0.3) || glow.shadeAway(held) > 0.04
            goneSince = here && !other ? nil : (goneSince ?? t)
            // Another thing right after this one looks like another lamp too. But a hand always moves a bit, and a lamp does not.
            let calm = still(2.4, t, max(0.02, 1.2 / max(1, glow.y)))
            // Going from one thing to the next passes the light of the empty room for a blink. That is not gone yet.
            emptySince = here ? nil : (emptySince ?? t)
            guard let gone = here ? goneSince : emptySince, t - gone > (here ? 2.5 : 0.4), !here || calm != nil else {
                state = .takeAway
                return
            }
            mustGo = false
            if here {
                base = calm ?? glow
                there = []
                state = .waiting
                return
            }
        }
        guard here else {
            // The light in the room changes slowly, and that is no thing.
            base = room * 0.98 + glow * 0.02
            there = []
            farLook = nil
            state = .waiting
            return
        }
        if let far = farLook {
            // Not dark again and again while nothing changes.
            let moved = abs(glow.y - far.y) > max(1, far.y * 0.08) || glow.shadeAway(far) > 0.01
            guard moved || t - farSince > 8 else {
                state = .tooFar
                return
            }
            farLook = nil
        }
        if there.isEmpty { thereSince = t }
        there.append(glow)
        if glow.y < max(0.8, room.y * 0.012) {
            state = .tooClose
            return
        }
        guard t - thereSince > 1.4, let calm = still(0.9, t, 0.05) else {
            state = .holding(0)
            return
        }
        looks = [.white: calm]
        next(.black, t)
    }

    private mutating func next(_ to: Lamp, _ t: Double) {
        lamp = to
        since = t
        recent = []
        phase = .measure
        state = .holding(progress(0))
    }

    private func progress(_ part: Double) -> Double {
        let at = Double(steps.firstIndex(of: lamp) ?? 0)
        return min(0.99, (at + min(1, part)) / Double(steps.count))
    }

    private mutating func measure(_ t: Double, _ start: Double) {
        guard let calm = settled(t, start, least: 2.1, most: 4.5) else {
            state = .holding(progress((t - start) / 2.6))
            return
        }
        if lamp == .white, let first = looks[.white] {
            guard abs(calm.y - first.y) <= max(1, first.y * 0.1), calm.shadeAway(first) <= 0.02 else {
                // Far in one half and close in the other makes a color that is nowhere.
                there = []
                phase = .wait
                state = .holding(0)
                return
            }
            looks[.white] = (first + calm) * 0.5
            finish()
            return
        }
        looks[lamp] = calm
        if lamp == .black {
            doubtful = leaks(calm)
            if doubtful && !(anyway && paper != nil) {
                farLook = looks[.white]
                lamp = .white
                since = nil
                recent = []
                there = []
                phase = .settle
                state = .tooFar
                return
            }
        }
        if let i = steps.firstIndex(of: lamp), i + 1 < steps.count {
            next(steps[i + 1], t)
            return
        }
        finish()
    }

    mutating func goOn() {
        anyway = true
        farLook = nil
    }

    /// In the dark there is no light to get in, and nothing to tell it by.
    private func leaks(_ black: Glow) -> Bool {
        guard let room = base, room.y > 3 else { return false }
        return black.y / room.y > SensorWatcher.most
    }

    private mutating func finish() {
        guard let white = looks[.white], let black = looks[.black] else { return }
        let light = white - black
        // While you brought it closer it was at the best distance for a moment. That one tells how light it really is.
        let best = there.filter { ($0 - black).shadeAway(light) < 0.02 }.map { $0.y - black.y }.max() ?? light.y
        let more = light.y > 0.5 ? min(1.3, max(1, best / light.y)) : 1
        if let paper = paper {
            state = .found(paper.tint(light * more))
        } else if let red = looks[.red], let green = looks[.green], let blue = looks[.blue], let new = PaperLamp(white: white, black: black, red: red, green: green, blue: blue) {
            let whole = PaperLamp(red: new.red * more, green: new.green * more, blue: new.blue * more)
            paper = whole
            state = .learned(whole)
        } else {
            state = .failed
        }
    }

    /// Ready for the next one, which starts when this thing is gone.
    mutating func again(learn: Bool = false) {
        if learn { paper = nil }
        lamp = .white
        phase = .settle
        since = nil
        recent = []
        there = []
        goneSince = nil
        emptySince = nil
        farLook = nil
        mustGo = base != nil
        state = base == nil ? .room : .takeAway
    }

    /// The middle of the last moment, when nothing moved in it.
    private func still(_ long: Double, _ t: Double, _ much: Double) -> Glow? {
        let part = recent.filter { t - $0.t <= long }.map { $0.glow }
        guard part.count >= 4, let first = recent.first, t - first.t >= long * 0.8 else { return nil }
        let mean = Glow.mean(part), light = part.map { $0.y }
        guard light.max()! - light.min()! <= max(0.6, mean.y * much) else { return nil }
        return Glow.mean(Array(part.suffix(max(4, part.count / 2))))
    }

    private func settled(_ t: Double, _ start: Double, least: Double, most: Double) -> Glow? {
        guard t - start >= least else { return nil }
        if let calm = still(0.6, t, 0.03) { return calm }
        guard t - start >= most else { return nil }
        return Glow.mean(recent.suffix(12).map { $0.glow })
    }

    /// What it is likely going to be, while you still bring it closer.
    func guess(_ glow: Glow) -> Tint? {
        guard let paper = paper, let room = base, lamp == .white, !there.isEmpty else { return nil }
        // The thing keeps most of the light of the room away.
        return paper.tint(glow - room * 0.15)
    }
}
