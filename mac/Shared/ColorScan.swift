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

/// Some colors out of one camera picture, all from the middle.
struct Patch {
    var tint: Tint
    /// How much the pieces differ from each other. A sheet of paper is even, a face is not.
    var spread: Double

    /// The middle value of every channel, so a glare, a seam or a finger does not count.
    init?(_ pieces: [Tint]) {
        guard pieces.count >= 9 else { return nil }
        func middle(_ list: [Double]) -> Double { list.sorted()[list.count / 2] }
        let center = Tint(r: middle(pieces.map { $0.r }), g: middle(pieces.map { $0.g }), b: middle(pieces.map { $0.b }))
        tint = center
        let far = pieces.map { center.distance($0) }.sorted()
        // The worst fifth may be anything.
        spread = far[min(far.count - 1, far.count * 4 / 5)]
    }

    init(tint: Tint, spread: Double) {
        self.tint = tint
        self.spread = spread
    }
}

/// Looks at one patch after the other, and says when you hold something still in front of the camera.
struct ScanWatcher {
    enum State: Equatable {
        /// Looking at the room first, so a white wall behind you is not taken for paper.
        case room
        case waiting
        /// Take it away for a moment, so the next scan is a new one.
        case takeAway
        /// So dark that it has to be on the lens itself.
        case tooClose
        /// Something is there. From 0 to 1, how long it has been still.
        case holding(Double)
        case found(Tint)
    }

    /// Pictures it has to be still for.
    var needs = 14
    private var room: [Patch] = []
    private var held: [Patch] = []
    /// What was just scanned. It has to go away before the next scan counts.
    private var gone: Tint?
    private var away = 0
    private var seen = 0
    private(set) var state = State.room

    init(needs: Int = 14) { self.needs = needs }

    mutating func look(_ patch: Patch) -> State {
        seen += 1
        // The first pictures of a camera are still getting used to the light.
        if seen <= 8 { return state }
        if !knowsRoom {
            room = room.suffix(5) + [patch]
            // The screen just became bright, and the camera needs a moment to get used to that. Three seconds is enough for any of them.
            let light = room.map { $0.tint.lab.l }
            knowsRoom = room.count == 6 && (light.max()! - light.min()! < 2.5 || seen >= 48)
            if knowsRoom { state = .waiting }
            return state
        }
        if let old = gone {
            away = old.distance(patch.tint) > 7 || patch.spread > 9 ? away + 1 : 0
            if away < 5 {
                state = .takeAway
                return state
            }
            gone = nil
        }
        let light = patch.tint.lab.l
        if light < 7 && patch.spread < 6 {
            held = []
            state = .tooClose
            return state
        }
        // The same thing that was there before you held anything up is the room.
        let same = room.allSatisfy { $0.tint.distance(patch.tint) < 9 && abs($0.spread - patch.spread) < 6 }
        still = same && patch.spread < 6 ? still + 1 : 0
        guard patch.spread < 9, !same else {
            held = []
            state = .waiting
            return state
        }
        if let last = held.last, last.tint.distance(patch.tint) > 5 { held = [] }
        held.append(patch)
        if held.count < needs {
            state = .holding(Double(held.count) / Double(needs))
        } else {
            state = .found(ScanWatcher.blend(held.suffix(needs / 2 + 1).map { $0.tint }))
        }
        return state
    }

    /// Ready for the next try. The room is still the same.
    mutating func again(after tint: Tint? = nil) {
        held = []
        gone = tint
        away = 0
        state = !knowsRoom ? .room : (tint == nil ? .waiting : .takeAway)
    }

    /// The room is known, so from here on the camera may stop adjusting itself.
    private(set) var knowsRoom = false
    private var still = 0
    /// Something even was already there at the start. That may be what you want to scan, or just a wall.
    var maybeAlreadyThere: Bool { still > 60 }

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

/// White paper tells what the camera makes of white in your light. Everything after that is measured against it.
struct WhitePaper: Codable, Equatable {
    var r = 1.0
    var g = 1.0
    var b = 1.0

    /// Paper reflects a little less than all light.
    static let paper = 0.86

    init() {}

    init?(seen: Tint) {
        let light = seen.lab
        // Something dark or colorful is no white paper.
        guard light.l > 35, sqrt(light.a * light.a + light.b * light.b) < 32 else { return nil }
        r = WhitePaper.paper / max(0.02, Tint.linear(seen.r))
        g = WhitePaper.paper / max(0.02, Tint.linear(seen.g))
        b = WhitePaper.paper / max(0.02, Tint.linear(seen.b))
    }

    /// Only the shade of your light. For a camera that keeps adjusting how bright it is, the rest means nothing.
    var shadeOnly: WhitePaper {
        var new = self
        let mean = (r + g + b) / 3
        new.r = r / mean
        new.g = g / mean
        new.b = b / mean
        return new
    }

    func correct(_ tint: Tint) -> Tint {
        Tint(r: Tint.screen(min(1, Tint.linear(tint.r) * r)), g: Tint.screen(min(1, Tint.linear(tint.g) * g)), b: Tint.screen(min(1, Tint.linear(tint.b) * b)))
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
    var pour: Pour = .surprise
    var site: ColorSite = .colorHexa
}
