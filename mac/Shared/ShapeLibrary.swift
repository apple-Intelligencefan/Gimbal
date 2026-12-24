import Foundation

/// Drawings that are ready to use: every letter, a few figures and signs. All in one stroke, the way a finger draws them.
/// The y axis points up. "x,y" is a corner, "a cx cy rx ry from to" is a piece of a circle in degrees.
enum ShapeLibrary {
    struct Drawing: Identifiable, Equatable {
        let name: String
        let recipe: String
        var id: String { name }
        var isLetter: Bool { name.count == 1 }
        var points: [Pt] { ShapeLibrary.path(recipe) }
    }

    static let all: [Drawing] = [
        // LIBRARY START
        ("A", "0.1,0 0.5,1 0.9,0 0.2,0.4"),
        ("B", "0.2,1 0.2,0 0.2,1 a 0.2 0.75 0.5 0.25 90 -90 a 0.2 0.25 0.6 0.25 90 -90"),
        ("C", "a 0.5 0.5 0.42 0.5 50 310"),
        ("D", "0.15,1 0.15,0 a 0.15 0.5 0.7 0.5 -90 90"),
        ("E", "a 0.5 0.75 0.35 0.25 40 270 a 0.5 0.25 0.38 0.25 90 320"),
        ("F", "0.85,1 0.2,1 0.2,0 0.2,0.5 0.7,0.5"),
        ("G", "a 0.5 0.5 0.42 0.5 50 350 0.92,0.45 0.5,0.45"),
        ("H", "0.15,1 0.15,0 0.15,0.5 0.85,0.5 0.85,1 0.85,0"),
        ("I", "0.2,1 0.8,1 0.5,1 0.5,0 0.2,0 0.8,0"),
        ("J", "0.75,1 0.75,0.25 a 0.45 0.25 0.3 0.25 0 -180"),
        ("K", "0.15,1 0.15,0 0.15,0.4 0.85,1 0.35,0.55 0.85,0"),
        ("L", "0.2,1 0.2,0 0.8,0"),
        ("M", "0.05,0 0.2,1 0.5,0.3 0.8,1 0.95,0"),
        ("N", "0.15,0 0.15,1 0.85,0 0.85,1"),
        ("O", "a 0.5 0.5 0.42 0.5 90 450"),
        ("P", "0.2,0 0.2,1 a 0.2 0.73 0.6 0.27 90 -90"),
        ("Q", "a 0.5 0.55 0.42 0.45 90 450 a 0.5 0.55 0.42 0.45 90 -30 0.55,0.35 1,0"),
        ("R", "0.2,0 0.2,1 a 0.2 0.73 0.55 0.27 90 -90 0.85,0"),
        ("S", "a 0.5 0.75 0.35 0.25 30 270 a 0.5 0.25 0.38 0.25 90 -150"),
        ("T", "0.1,1 0.9,1 0.5,1 0.5,0"),
        ("U", "0.15,1 0.15,0.35 a 0.5 0.35 0.35 0.35 180 360 0.85,1"),
        ("V", "0.1,1 0.5,0 0.9,1"),
        ("W", "0,1 0.25,0 0.5,0.7 0.75,0 1,1"),
        ("X", "0.1,1 0.9,0 0.9,1 0.1,0"),
        ("Y", "0.1,1 0.5,0.5 0.9,1 0.35,0"),
        ("Z", "0.1,1 0.9,1 0.1,0 0.9,0"),
        ("Heart", "0.5,0.7 a 0.28 0.75 0.23 0.23 0 200 0.5,0 0.93,0.67 a 0.72 0.75 0.23 0.23 -20 180"),
        ("Star", "0.2,0 0.5,1 0.8,0 0.02,0.62 0.98,0.62 0.2,0"),
        ("Triangle", "0.5,0.95 0.05,0.1 0.95,0.1 0.5,0.95"),
        ("Square", "0.1,0.9 0.1,0.1 0.9,0.1 0.9,0.9 0.1,0.9"),
        ("Infinity", "a 0.25 0.5 0.25 0.22 0 360 a 0.75 0.5 0.25 0.22 180 -180"),
        ("Spiral", "a 0.5 0.5 0.1 0.1 180 0 a 0.4 0.5 0.2 0.2 0 -180 a 0.5 0.5 0.3 0.3 180 0 a 0.4 0.5 0.4 0.4 0 -180 a 0.5 0.5 0.5 0.5 180 20"),
        ("Wave", "a 0.17 0.5 0.17 0.25 180 0 a 0.5 0.5 0.16 0.25 180 360 a 0.83 0.5 0.17 0.25 180 0"),
        ("Lightning", "0.7,1 0.25,0.45 0.75,0.55 0.3,0"),
        ("Arrow", "0,0.5 1,0.5 0.65,0.85 1,0.5 0.65,0.15"),
        ("Question", "a 0.5 0.72 0.32 0.28 170 -60 0.5,0.4 0.5,0"),
        // LIBRARY END
    ].map { Drawing(name: $0.0, recipe: $0.1) }

    static func drawing(_ name: String) -> Drawing? { all.first { $0.name == name } }

    /// Every piece in small steps, so corners and curves have the same number of points.
    static func path(_ recipe: String) -> [Pt] {
        var out: [Pt] = []
        func go(to p: Pt) {
            guard let from = out.last else {
                out.append(p)
                return
            }
            guard hypot(p.x - from.x, p.y - from.y) > 0.001 else { return }
            for step in 1...12 {
                let t = Double(step) / 12
                out.append(Pt(x: from.x + (p.x - from.x) * t, y: from.y + (p.y - from.y) * t))
            }
        }
        let words = recipe.split(separator: " ").map(String.init)
        var i = 0
        while i < words.count {
            if words[i] == "a", i + 6 < words.count {
                let n = words[(i + 1)...(i + 6)].compactMap { Double($0) }
                guard n.count == 6 else { return [] }
                for step in 0...24 {
                    let angle = (n[4] + (n[5] - n[4]) * Double(step) / 24) * .pi / 180
                    let p = Pt(x: n[0] + n[2] * cos(angle), y: n[1] + n[3] * sin(angle))
                    if step == 0 { go(to: p) } else { out.append(p) }
                }
                i += 7
            } else {
                let n = words[i].split(separator: ",").compactMap { Double($0) }
                guard n.count == 2 else { return [] }
                go(to: Pt(x: n[0], y: n[1]))
                i += 1
            }
        }
        return out
    }
}
