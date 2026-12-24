import Foundation

/// Compares one stroke with the shapes the user taught the app.
/// The direction of a stroke matters, the place and size do not.
enum Recognizer {
    static let count = 48

    struct Template {
        let shape: PadShape
        let strokes: [Prepared]
    }

    struct Prepared {
        let points: [Pt]
        let headings: [Pt]
        let length: Double
        let closed: Bool
    }

    struct Match {
        let shape: PadShape
        let score: Double
    }

    static func templates(_ shapes: [PadShape]) -> [Template] {
        shapes.filter { $0.on }.map { shape in
            Template(shape: shape, strokes: shape.samples.compactMap { prepare($0) })
        }
    }

    static func length(_ pts: [Pt]) -> Double {
        guard pts.count > 1 else { return 0 }
        var total = 0.0
        for i in 1..<pts.count { total += hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y) }
        return total
    }

    static func resample(_ pts: [Pt], _ n: Int = count) -> [Pt] {
        let total = length(pts)
        guard let first = pts.first, let last = pts.last, total > 0 else { return pts }
        let gap = total / Double(n - 1)
        var out = [first]
        var previous = first
        var carried = 0.0
        var i = 1
        while i < pts.count && out.count < n {
            let next = pts[i]
            let d = hypot(next.x - previous.x, next.y - previous.y)
            if d > 0 && carried + d >= gap {
                let t = (gap - carried) / d
                let p = Pt(x: previous.x + t * (next.x - previous.x), y: previous.y + t * (next.y - previous.y))
                out.append(p)
                previous = p
                carried = 0
            } else {
                carried += d
                previous = next
                i += 1
            }
        }
        while out.count < n { out.append(last) }
        return out
    }

    static func prepare(_ raw: [Pt]) -> Prepared? {
        guard raw.count > 3, length(raw) > 0.01 else { return nil }
        let pts = calm(resample(raw))
        let xs = pts.map { $0.x }, ys = pts.map { $0.y }
        let w = (xs.max() ?? 0) - (xs.min() ?? 0)
        let h = (ys.max() ?? 0) - (ys.min() ?? 0)
        let size = max(w, h)
        guard size > 0.001, pts.count == count else { return nil }
        let cx = xs.reduce(0, +) / Double(count)
        let cy = ys.reduce(0, +) / Double(count)
        let norm = pts.map { Pt(x: ($0.x - cx) / size, y: ($0.y - cy) / size) }
        let ends = hypot(norm[0].x - norm[count - 1].x, norm[0].y - norm[count - 1].y)
        let closed = ends < 0.3 && min(w, h) / size > 0.45
        return Prepared(points: norm, headings: headings(norm, closed), length: length(norm), closed: closed)
    }

    /// Takes the trembling out of a stroke. The first and last point stay where they are.
    private static func calm(_ pts: [Pt]) -> [Pt] {
        var out = pts
        for i in pts.indices {
            let reach = min(2, min(i, pts.count - 1 - i))
            var x = 0.0, y = 0.0
            for k in (i - reach)...(i + reach) {
                x += pts[k].x
                y += pts[k].y
            }
            let n = Double(2 * reach + 1)
            out[i] = Pt(x: x / n, y: y / n)
        }
        return out
    }

    /// Which way the finger goes at every point, measured over a few points.
    private static func headings(_ pts: [Pt], _ closed: Bool) -> [Pt] {
        let n = pts.count
        return pts.indices.map { i -> Pt in
            let a = closed ? pts[(i - 3 + n) % n] : pts[max(0, i - 3)]
            let b = closed ? pts[(i + 3) % n] : pts[min(n - 1, i + 3)]
            let x = b.x - a.x, y = b.y - a.y
            let size = max(hypot(x, y), 0.000001)
            return Pt(x: x / size, y: y / size)
        }
    }

    /// 1 is the same stroke, 0 is nothing like it.
    static func score(_ a: Prepared, _ b: Prepared) -> Double {
        if a.closed != b.closed { return 0 }
        // A straight line has to be really straight. A long, winding shape gets more room.
        let ratio = min(a.length, b.length) / max(a.length, b.length)
        if ratio < (min(a.length, b.length) < 1.3 ? 0.92 : 0.68) { return 0 }
        var best = Double.infinity
        for degrees in stride(from: -14.0, through: 14.0, by: 7.0) {
            let angle = degrees * .pi / 180
            let turned = rotate(a.points, angle)
            let ways = rotate(a.headings, angle)
            if a.closed {
                // A closed shape may start anywhere and go either way round.
                let backPoints = Array(turned.reversed())
                let backWays = ways.reversed().map { Pt(x: -$0.x, y: -$0.y) }
                for shift in stride(from: 0, to: count, by: 2) {
                    best = min(best, distance(turned, ways, b, shift, best))
                    best = min(best, distance(backPoints, backWays, b, shift, best))
                }
            } else {
                best = min(best, distance(turned, ways, b, 0, best))
            }
        }
        return max(0, 1 - best / (0.32 + 0.10 * min(b.length, 4)))
    }

    static func match(_ stroke: [Pt], _ templates: [Template], strictness: Double) -> Match? {
        guard let mine = prepare(stroke) else { return nil }
        var ranked: [Match] = []
        for template in templates {
            let top = template.strokes.map { score(mine, $0) }.max() ?? 0
            ranked.append(Match(shape: template.shape, score: top))
        }
        ranked.sort { $0.score > $1.score }
        guard let first = ranked.first, first.score >= 0.70 + 0.16 * strictness else { return nil }
        // When two shapes are nearly as likely, do nothing instead of guessing.
        if ranked.count > 1 && first.score - ranked[1].score < 0.03 + 0.05 * strictness { return nil }
        return first
    }

    /// The existing shape that a new one looks too much like, if there is one.
    static func clash(_ samples: [[Pt]], with shapes: [PadShape]) -> PadShape? {
        let mine = samples.compactMap { prepare($0) }
        for template in templates(shapes) {
            for a in mine {
                for b in template.strokes where score(a, b) > 0.72 { return template.shape }
            }
        }
        return nil
    }

    private static func rotate(_ pts: [Pt], _ angle: Double) -> [Pt] {
        if angle == 0 { return pts }
        let c = cos(angle), s = sin(angle)
        return pts.map { Pt(x: $0.x * c - $0.y * s, y: $0.x * s + $0.y * c) }
    }

    /// How far apart two strokes are, in place and in heading. Gives up early past the limit.
    private static func distance(_ pts: [Pt], _ ways: [Pt], _ b: Prepared, _ shift: Int, _ limit: Double) -> Double {
        let stop = limit * Double(count)
        var sum = 0.0
        for i in 0..<count {
            let k = (i + shift) % count
            let p = pts[k], q = b.points[i], u = ways[k], v = b.headings[i]
            sum += hypot(p.x - q.x, p.y - q.y) + 0.16 * (1 - (u.x * v.x + u.y * v.y))
            if sum > stop { return .infinity }
        }
        return sum / Double(count)
    }
}

/// Shapes that work before the user has drawn any. The y axis points up, as on the trackpad.
enum StarterShapes {
    private static func path(_ corners: [(Double, Double)]) -> [Pt] {
        var out: [Pt] = []
        for i in 1..<corners.count {
            let a = corners[i - 1], b = corners[i]
            for step in 0..<12 {
                let t = Double(step) / 12
                out.append(Pt(x: a.0 + (b.0 - a.0) * t, y: a.1 + (b.1 - a.1) * t))
            }
        }
        if let end = corners.last { out.append(Pt(x: end.0, y: end.1)) }
        return out
    }

    private static let circle: [Pt] = (0...40).map { i -> Pt in
        let a = Double(i) / 40 * 2 * Double.pi + Double.pi / 2
        return Pt(x: 0.5 + 0.4 * cos(a), y: 0.5 + 0.4 * sin(a))
    }

    static var all: [PadShape] {
        [
            PadShape(name: "Circle", samples: [circle], action: PadAction(.appWindows)),
            PadShape(name: "Line Up", samples: [path([(0.5, 0.1), (0.5, 0.9)])], action: PadAction(.missionControl)),
            PadShape(name: "Line Down", samples: [path([(0.5, 0.9), (0.5, 0.1)])], action: PadAction(.showDesktop)),
            PadShape(name: "Line Left", samples: [path([(0.9, 0.5), (0.1, 0.5)])], action: PadAction(.back)),
            PadShape(name: "Line Right", samples: [path([(0.1, 0.5), (0.9, 0.5)])], action: PadAction(.forward)),
            PadShape(name: "Check", samples: [path([(0.1, 0.45), (0.35, 0.15), (0.9, 0.9)])], action: PadAction(.save)),
            PadShape(name: "Peak", samples: [path([(0.1, 0.1), (0.5, 0.9), (0.9, 0.1)])], action: PadAction(.shotArea)),
            PadShape(name: "Corner", samples: [path([(0.2, 0.9), (0.2, 0.1), (0.8, 0.1)])], action: PadAction(.lockScreen)),
            PadShape(name: "Zigzag", samples: [path([(0.1, 0.9), (0.9, 0.9), (0.1, 0.1), (0.9, 0.1)])], action: PadAction(.undo)),
        ]
    }
}
