import CoreGraphics
import Foundation

/// How one app works, step by step. guides/content.py holds the words and the moving pictures, for the Mac, Windows and GitHub.
struct Guide: Decodable, Identifiable {
    struct Step: Decodable {
        let title: String
        let line: String
        let only: String?
        /// How many seconds the picture moves, and the moment that says most when nothing may move.
        let s: Double
        let still: Double
        let scene: [Piece]
    }
    struct Tip: Decodable { let line: String; let only: String? }
    struct Help: Decodable { let ask: String; let line: String; let only: String? }

    let id: String
    let title: String
    let line: String
    let only: String?
    let steps: [Step]
    let tips: [Tip]
    let help: [Help]
}

/// One box, text or path of a moving picture.
struct Piece: Decodable {
    /// A number, or moments with a number each. It glides from one to the next.
    struct Num: Decodable {
        let moments: [(at: Double, value: Double)]

        init(from decoder: Decoder) throws {
            let box = try decoder.singleValueContainer()
            if let one = try? box.decode(Double.self) {
                moments = [(0, one)]
            } else {
                moments = try box.decode([[Double]].self).filter { $0.count == 2 }.map { ($0[0], $0[1]) }
            }
        }

        func value(_ t: Double) -> Double {
            guard let first = moments.first, let last = moments.last else { return 0 }
            if t <= first.at { return first.value }
            for (a, b) in zip(moments, moments.dropFirst()) where t <= b.at {
                if b.at <= a.at { return b.value }
                let p = (t - a.at) / (b.at - a.at)
                return a.value + (b.value - a.value) * p * p * (3 - 2 * p)
            }
            return last.value
        }
    }

    /// The name of a color, or its six letters and numbers, with how much of it you see.
    struct Paint: Decodable {
        let name: String
        let strength: Double

        init(from decoder: Decoder) throws {
            let parts = try decoder.singleValueContainer().decode(String.self).split(separator: "/")
            name = parts.first.map(String.init) ?? ""
            strength = parts.count > 1 ? Double(parts[1]) ?? 1 : 1
        }
    }

    let k: String
    let x: Num?, y: Num?, w: Num?, h: Num?, r: Double?
    let f: Paint?, s: Paint?, sw: Double?
    let o: Num?, p: Num?
    let t: String?, z: Double?, a: String?
    let d: [Double]?, c: Int?
    let only: String?
}

enum Guides {
    /// The size that every picture is drawn for.
    static let field = CGSize(width: 360, height: 210)

    /// Read once, and only when somebody opens a guide.
    static let all: [Guide] = (try? read(guideData)) ?? []

    static func read(_ text: String) throws -> [Guide] {
        func mine(_ only: String?) -> Bool { only == nil || only == "mac" }
        return try JSONDecoder().decode([Guide].self, from: Data(text.utf8)).filter { mine($0.only) }.map { g in
            Guide(id: g.id, title: g.title, line: g.line, only: nil,
                  steps: g.steps.filter { mine($0.only) }.map { s in
                      Guide.Step(title: s.title, line: s.line, only: nil, s: s.s, still: s.still, scene: s.scene.filter { mine($0.only) })
                  },
                  tips: g.tips.filter { mine($0.only) }, help: g.help.filter { mine($0.only) })
        }
    }

    static func of(_ id: String) -> Guide? { all.first { $0.id == id } }

    /// The guides name your own keys, not the ones Gimbal starts with.
    static func words(_ text: String, _ config: Config) -> String {
        guard text.contains("{") else { return text }
        var out = text.replacingOccurrences(of: "{key}", with: config.trigger.title)
        let keys = [("{clip}", config.parts.clipboard.shortcut), ("{files}", config.parts.files.shortcut), ("{cargo}", config.parts.cargo.shortcut), ("{scan}", config.parts.colors.shortcut)]
        for (name, combo) in keys { out = out.replacingOccurrences(of: name, with: KeyCombo(combo)?.pretty ?? "Its Shortcut") }
        return out
    }

    // MARK: Which ones you have seen

    private static var file: URL { Store.shared("guides-seen") }

    static func seen() -> Set<String> {
        Set(((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init))
    }

    static func save(_ seen: Set<String>) {
        try? FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
        try? seen.sorted().joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}
