import Foundation

/// A color the way a screen shows it: red, green and blue from 0 to 1 in sRGB.
struct Tint: Codable, Equatable {
    var r: Double
    var g: Double
    var b: Double

    init(r: Double, g: Double, b: Double) {
        self.r = min(1, max(0, r))
        self.g = min(1, max(0, g))
        self.b = min(1, max(0, b))
    }

    init?(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# \n"))
        guard clean.count == 6, let value = UInt32(clean, radix: 16) else { return nil }
        self.init(r: Double((value >> 16) & 0xFF) / 255, g: Double((value >> 8) & 0xFF) / 255, b: Double(value & 0xFF) / 255)
    }

    /// Six signs, without the #.
    var hex: String { String(format: "%02X%02X%02X", Tint.byte(r), Tint.byte(g), Tint.byte(b)) }
    var rgb: String { "rgb(\(Tint.byte(r)), \(Tint.byte(g)), \(Tint.byte(b)))" }

    private static func byte(_ value: Double) -> Int { Int((min(1, max(0, value)) * 255).rounded()) }

    // MARK: Light

    /// Light adds up in these figures, and not in the ones of the screen.
    static func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    static func screen(_ v: Double) -> Double { v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1 / 2.4) - 0.055 }

    var shine: Double { 0.2126 * Tint.linear(r) + 0.7152 * Tint.linear(g) + 0.0722 * Tint.linear(b) }

    /// How light it looks, from 0 to 100, and how far it is from gray in two directions.
    var lab: (l: Double, a: Double, b: Double) {
        let red = Tint.linear(r), green = Tint.linear(g), blue = Tint.linear(b)
        func f(_ t: Double) -> Double { t > 0.008856 ? cbrt(t) : 7.787 * t + 16 / 116 }
        let x = f((0.4124 * red + 0.3576 * green + 0.1805 * blue) / 0.9505)
        let y = f(0.2126 * red + 0.7152 * green + 0.0722 * blue)
        let z = f((0.0193 * red + 0.1192 * green + 0.9505 * blue) / 1.089)
        return (116 * y - 16, 500 * (x - y), 200 * (y - z))
    }

    /// Under 2 nobody sees the difference, over 10 everybody does.
    func distance(_ other: Tint) -> Double {
        let p = lab, q = other.lab
        return sqrt(pow(p.l - q.l, 2) + pow(p.a - q.a, 2) + pow(p.b - q.b, 2))
    }

    /// White letters on it, or dark ones?
    var wantsWhite: Bool { lab.l < 62 }

    var hsv: (h: Double, s: Double, v: Double) {
        let top = max(r, g, b), low = min(r, g, b), d = top - low
        guard d > 0 else { return (0, 0, top) }
        var h = top == r ? (g - b) / d : (top == g ? 2 + (b - r) / d : 4 + (r - g) / d)
        if h < 0 { h += 6 }
        return (h / 6, d / top, top)
    }

    init(h: Double, s: Double, v: Double) {
        let six = (h - h.rounded(.down)) * 6, part = six - six.rounded(.down)
        let p = v * (1 - s), q = v * (1 - s * part), t = v * (1 - s * (1 - part))
        switch Int(six) % 6 {
        case 0: self.init(r: v, g: t, b: p)
        case 1: self.init(r: q, g: v, b: p)
        case 2: self.init(r: p, g: v, b: t)
        case 3: self.init(r: p, g: q, b: v)
        case 4: self.init(r: t, g: p, b: v)
        default: self.init(r: v, g: p, b: q)
        }
    }

    /// The way websites write it with a shade from 0 to 360.
    var hsl: String {
        let top = max(r, g, b), low = min(r, g, b), l = (top + low) / 2
        let s = top == low ? 0 : (top - low) / (1 - abs(2 * l - 1))
        return "hsl(\(Int((hsv.h * 360).rounded()) % 360), \(Int((s * 100).rounded()))%, \(Int((l * 100).rounded()))%)"
    }

    /// The nearest name people use for it.
    var name: String { Tint.names.min { distance($0.1) < distance($1.1) }?.0 ?? "Color" }

    private static let names: [(String, Tint)] = [
        ("White", "FFFFFF"), ("Cream", "FFF4D6"), ("Ivory", "F4EEDF"), ("Light Gray", "D0D0D0"), ("Gray", "8C8C8C"), ("Dark Gray", "4A4A4A"), ("Black", "0B0B0B"),
        ("Red", "E0231C"), ("Dark Red", "8A1512"), ("Coral", "FF6F55"), ("Salmon", "F9A08B"), ("Orange", "FF8A1E"), ("Amber", "FFB81C"), ("Peach", "FFCBA4"),
        ("Yellow", "FFE11A"), ("Lemon", "FFF27A"), ("Gold", "C79A2B"), ("Mustard", "B98A17"), ("Olive", "6F7220"), ("Lime", "A6DB2A"), ("Light Green", "9BE29B"),
        ("Green", "26A53A"), ("Dark Green", "14542A"), ("Mint", "A9EBD0"), ("Teal", "14807E"), ("Turquoise", "2CCFC4"), ("Cyan", "25C8F2"), ("Sky Blue", "7DBEF2"),
        ("Blue", "1F5FE0"), ("Dark Blue", "15306E"), ("Navy", "0F1C40"), ("Indigo", "3F35A6"), ("Lavender", "C5B5F2"), ("Purple", "7D35C2"), ("Dark Purple", "3F1A5E"),
        ("Magenta", "D32BB5"), ("Pink", "FF8AC0"), ("Light Pink", "FFCFE0"), ("Hot Pink", "FF2F86"), ("Wine", "6B1631"), ("Brown", "744524"), ("Dark Brown", "3C2415"),
        ("Tan", "CDA277"), ("Copper", "BC6A3C"), ("Beige", "E5D3B3"),
    ].map { ($0.0, Tint(hex: $0.1)!) }
}

/// One camera picture as 16 by 12 colors. The rest of the picture is never looked at, and nothing is kept.
struct Shot {
    static let wide = 16, high = 12
    let cells: [Tint]
    /// The middle value of every channel, so a glare, a seam or a finger does not count.
    let middle: Tint
    /// How much the pieces in the middle differ. A sheet of paper is even, a face is not.
    let spread: Double

    private static let inner = (0..<wide * high).filter { (6...9).contains($0 % wide) && (4...7).contains($0 / wide) }
    private static let outer = (0..<wide * high).filter { $0 % wide <= 3 || $0 % wide >= 12 || $0 / wide <= 1 || $0 / wide >= 10 }

    init(_ cell: (Int, Int) -> Tint) {
        let all = (0..<Shot.wide * Shot.high).map { cell($0 % Shot.wide, $0 / Shot.wide) }
        let mid = Shot.inner.map { all[$0] }, center = Shot.median(mid)
        cells = all
        middle = center
        // The worst fifth may be anything.
        spread = mid.map { center.distance($0) }.sorted()[mid.count * 4 / 5]
    }

    static func median(_ tints: [Tint]) -> Tint {
        func middle(_ list: [Double]) -> Double { list.sorted()[list.count / 2] }
        return Tint(r: middle(tints.map { $0.r }), g: middle(tints.map { $0.g }), b: middle(tints.map { $0.b }))
    }

    enum Sheet: Equatable { case none, glare, paper(Tint) }

    /// White paper around the thing in the middle. It has to be new: a white wall that was already there has another light on it.
    func sheet(_ room: Shot?) -> Sheet {
        let bright = Shot.outer.map { cells[$0] }.sorted { $0.shine > $1.shine }.prefix(Shot.outer.count * 3 / 10)
        let white = Shot.median(Array(bright)), light = white.lab
        // Every camera gives white its own shade, so it only has to be light and not clearly colorful.
        guard light.l > 45, sqrt(light.a * light.a + light.b * light.b) < 30 else { return .none }
        let like = Shot.outer.filter { cells[$0].distance(white) < 9 }
        guard like.count >= Shot.outer.count * 35 / 100 else { return .none }
        if let room = room, like.filter({ room.cells[$0].distance(cells[$0]) > 6 }).count < like.count * 6 / 10 { return .none }
        let paper = Shot.median(like.map { cells[$0] })
        // A channel that is full tells nothing anymore.
        return max(paper.r, paper.g, paper.b) > 0.985 ? .glare : .paper(paper)
    }

    /// Both get the same light and the same moods of the camera, so what is left is the color itself.
    static func against(_ thing: Tint, _ paper: Tint) -> Tint {
        func one(_ t: Double, _ p: Double) -> Double { Tint.screen(min(1, Tint.linear(t) / max(0.01, Tint.linear(p)) * PaperLamp.paper)) }
        return Tint(r: one(thing.r, paper.r), g: one(thing.g, paper.g), b: one(thing.b, paper.b))
    }
}

/// Looks at one picture after the other, and says when you hold something still in front of the camera.
struct ScanWatcher {
    enum State: Equatable {
        /// Looking at the room first, so a white wall behind you is not taken for paper.
        case room
        case waiting
        /// Take it away for a moment, so the next scan is a new one.
        case takeAway
        /// So dark that it has to be on the lens itself.
        case tooClose
        /// Something is there, but no white paper around it.
        case noPaper
        case glare
        /// Something is there. From 0 to 1, how long it has been still.
        case holding(Double)
        case found(Tint)
    }

    /// Pictures it has to be still for.
    var needs = 14
    /// Without paper is fine too. A camera only guesses then.
    var rough = false
    private var room: [Shot] = []
    private var held: [Tint] = []
    private var heldExact = false
    private var missed = 0
    /// What was just scanned. It has to go away before the next scan counts.
    private var gone: Tint?
    private var away = 0
    private var seen = 0
    private(set) var state = State.room
    /// What it looks like now, measured against the paper when there is one.
    private(set) var live = Tint(r: 1, g: 1, b: 1)
    /// The last color was measured against white paper.
    private(set) var exact = false
    private(set) var knowsRoom = false

    init(needs: Int = 14) { self.needs = needs }

    private static let blank = Tint(r: Tint.screen(PaperLamp.paper), g: Tint.screen(PaperLamp.paper), b: Tint.screen(PaperLamp.paper))

    mutating func look(_ shot: Shot) -> State {
        seen += 1
        live = shot.middle
        // The first pictures of a camera are still getting used to the light.
        if seen <= 8 { return state }
        guard knowsRoom, let last = room.last else {
            room = room.suffix(5) + [shot]
            // The screen just became bright, and the camera needs a moment to get used to that. Three seconds is enough for any of them.
            let light = room.map { $0.middle.lab.l }
            knowsRoom = room.count == 6 && (light.max()! - light.min()! < 2.5 || seen >= 48)
            if knowsRoom { state = .waiting }
            return state
        }
        let sheet = shot.sheet(last)
        var good = false
        if case .paper(let paper) = sheet {
            good = true
            live = Shot.against(shot.middle, paper)
        }
        let tint = live
        // The same thing that was there before you held anything up is the room.
        let same = sheet == .none && room.allSatisfy { $0.middle.distance(shot.middle) < 9 && abs($0.spread - shot.spread) < 6 }
        if let old = gone {
            let other = same || shot.spread > 9 || old.distance(tint) > 7
            away = other ? away + 1 : 0
            // The camera drifts, so the same thing slowly gets another color. Only a jump is something new.
            if !other { gone = tint }
            if away < 5 {
                state = .takeAway
                return state
            }
            gone = nil
        }
        if sheet == .glare { return stop(.glare) }
        if !good && shot.middle.lab.l < 7 && shot.spread < 6 { return stop(.tooClose) }
        if same || shot.spread >= 9 { return stop(.waiting) }
        if !good && !rough {
            // A finger over the paper for a moment is no reason to start again.
            missed += 1
            return !held.isEmpty && missed <= 3 ? state : stop(.noPaper)
        }
        missed = 0
        if let before = held.last, heldExact != good || before.distance(tint) > 5 { held = [] }
        heldExact = good
        held.append(tint)
        // Only the paper, and nothing on it yet. White is a color too, but it takes a little longer.
        let long = good && tint.distance(ScanWatcher.blank) < 4 ? needs * 3 : needs
        if held.count < long {
            state = .holding(Double(held.count) / Double(long))
        } else {
            exact = good
            state = .found(ScanWatcher.blend(Array(held.suffix(needs / 2 + 1))))
        }
        return state
    }

    private mutating func stop(_ why: State) -> State {
        held = []
        missed = 0
        state = why
        return why
    }

    /// Ready for the next try. The room is still the same.
    mutating func again(after tint: Tint? = nil) {
        held = []
        gone = tint
        away = 0
        state = !knowsRoom ? .room : (tint == nil ? .waiting : .takeAway)
    }

    /// One color out of a few, in light and not in screen figures.
    static func blend(_ tints: [Tint]) -> Tint {
        guard !tints.isEmpty else { return Tint(r: 0, g: 0, b: 0) }
        func mean(_ part: (Tint) -> Double) -> Double { Tint.screen(tints.map { Tint.linear(part($0)) }.reduce(0, +) / Double(tints.count)) }
        return Tint(r: mean { $0.r }, g: mean { $0.g }, b: mean { $0.b })
    }

    /// Three scans: the two that are closest to each other count, so one bad try does no harm.
    static func agree(_ tints: [Tint]) -> (tint: Tint, apart: Double) {
        guard tints.count > 2 else { return (blend(tints), tints.count == 2 ? tints[0].distance(tints[1]) : 0) }
        var best = (0, 1, Double.infinity)
        for i in tints.indices {
            for j in tints.indices where j > i {
                let d = tints[i].distance(tints[j])
                if d < best.2 { best = (i, j, d) }
            }
        }
        let pair = blend([tints[best.0], tints[best.1]])
        let near = tints.filter { $0.distance(pair) < 6 }
        return (blend(near.count > 2 ? near : [tints[best.0], tints[best.1]]), tints.map { $0.distance(pair) }.max() ?? 0)
    }
}

/// A color you scanned.
struct ScanEntry: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var hex: String
    var at = Date()

    var tint: Tint { Tint(hex: hex) ?? Tint(r: 0, g: 0, b: 0) }
}

/// The colors you scanned, on this Mac only.
struct ScanBook: Codable, Equatable {
    var entries: [ScanEntry] = []

    static let most = 60

    mutating func add(_ hex: String, at: Date = Date()) -> ScanEntry {
        let new = ScanEntry(hex: hex, at: at)
        entries = Array(([new] + entries.filter { $0.hex != hex }).prefix(ScanBook.most))
        return new
    }

    /// A better scan takes the place of the wrong one.
    mutating func replace(_ id: String, with hex: String) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].hex = hex
        entries = entries.enumerated().filter { $0.offset == i || $0.element.hex != hex }.map { $0.element }
    }

    static var file: URL { Store.shared("colors.json") }

    static func load(_ url: URL = file) -> ScanBook {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(ScanBook.self, from: $0) } ?? ScanBook()
    }

    func save(_ url: URL = file) {
        guard let data = try? Store.encode(self) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// A page on the web that shows the color to anybody you send it to.
enum ColorSite: String, Codable, CaseIterable, Identifiable {
    case colorHexa, coolors
    var id: String { rawValue }

    var title: String {
        switch self {
        case .colorHexa: return "ColorHexa"
        case .coolors: return "Coolors"
        }
    }

    func link(_ hex: String) -> URL {
        let code = hex.lowercased()
        switch self {
        case .colorHexa: return URL(string: "https://www.colorhexa.com/\(code)")!
        case .coolors: return URL(string: "https://coolors.co/\(code)")!
        }
    }
}

/// How the color covers the screen.
enum Pour: String, Codable, CaseIterable, Identifiable {
    case liquid, dots, rings, surprise
    var id: String { rawValue }

    var title: String {
        switch self {
        case .liquid: return "Liquid"
        case .dots: return "Dots"
        case .rings: return "Rings"
        case .surprise: return "Surprise Me"
        }
    }
}

struct ScanSettings: Codable, Equatable {
    var on = false
    var shortcut = "ctrl+alt+cmd+c"
    /// Three scans in a row, and the best of them.
    var threeTimes = false
    var copyAtOnce = true
    var fullLight = true
    /// Measures with the color sensor when this Mac has one, and not with the camera.
    var sensor = true
    var pour: Pour = .surprise
    var site: ColorSite = .colorHexa
}
