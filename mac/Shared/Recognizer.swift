import Foundation

/// Compares one stroke with the shapes the user taught the app.
/// The direction of a stroke matters, the place and size do not. Drawn a bit crooked, oval or not quite closed is fine.
enum Recognizer {
    static let count = 48

    struct Template {
        let shape: PadShape
        let strokes: [Prepared]
    }

    /// One way to look at a stroke: in the middle, one unit big.
    struct Form {
        let points: [Pt]
        let headings: [Pt]
        let length: Double
        /// How squeezed it was before it was evened out. 1 is not at all.
        var thin = 1.0
    }

    struct Prepared {
        let plain: Form
        /// The same without being squeezed, so a wide peak and a narrow peak are both a peak.
        let even: Form?
        /// The part that goes round, evened out and with the last gap closed, so an oval is a circle too.
        let loop: Form?
        /// A shape that ends where it started may be drawn from any point and either way round.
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
        let size = box(pts)
        guard max(size.x, size.y) > 0.001, pts.count == count else { return nil }
        let plain = form(pts, closed: false)
        let round = loop(pts).flatMap { even($0) }.map { form($0.points, closed: true, thin: $0.thin) }
        let ends = hypot(plain.points[0].x - plain.points[count - 1].x, plain.points[0].y - plain.points[count - 1].y)
        return Prepared(
            plain: plain, even: even(pts).map { form($0.points, closed: false, thin: $0.thin) },
            loop: round, closed: round != nil && ends < 0.3)
    }

    private static func box(_ pts: [Pt]) -> Pt {
        let xs = pts.map { $0.x }, ys = pts.map { $0.y }
        return Pt(x: (xs.max() ?? 0) - (xs.min() ?? 0), y: (ys.max() ?? 0) - (ys.min() ?? 0))
    }

    private static func middle(_ pts: [Pt]) -> Pt {
        let sum = pts.reduce(Pt(x: 0, y: 0)) { Pt(x: $0.x + $1.x, y: $0.y + $1.y) }
        return Pt(x: sum.x / Double(pts.count), y: sum.y / Double(pts.count))
    }

    private static func form(_ pts: [Pt], closed: Bool, thin: Double = 1) -> Form {
        let wide = box(pts), c = middle(pts), size = max(wide.x, wide.y, 0.000001)
        let norm = pts.map { Pt(x: ($0.x - c.x) / size, y: ($0.y - c.y) / size) }
        let last = closed ? hypot(norm[0].x - norm[count - 1].x, norm[0].y - norm[count - 1].y) : 0
        return Form(points: norm, headings: headings(norm, closed), length: length(norm) + last, thin: thin)
    }

    /// Makes an oval round and a squeezed shape as wide as it is high, without turning it.
    /// Not for lines: stretched far enough, everything looks like something.
    private static func even(_ pts: [Pt]) -> (points: [Pt], thin: Double)? {
        let c = middle(pts)
        var xx = 0.0, yy = 0.0, xy = 0.0
        for p in pts {
            let x = p.x - c.x, y = p.y - c.y
            xx += x * x
            yy += y * y
            xy += x * y
        }
        let half = (xx + yy) / 2, reach = hypot((xx - yy) / 2, xy)
        let thin = (max(half - reach, 0) / max(half + reach, 0.000000001)).squareRoot()
        guard thin >= 0.25 else { return nil }
        let angle = 0.5 * atan2(2 * xy, xx - yy), k = cos(angle), s = sin(angle), more = 1 / thin - 1
        let out = pts.map { p -> Pt in
            let x = p.x - c.x, y = p.y - c.y, across = (y * k - x * s) * more
            return Pt(x: x - s * across, y: y + k * across)
        }
        return (out, thin)
    }

    /// The part of a stroke that goes round, without the tail of a finger that went too far. Nobody ends exactly where they began.
    private static func loop(_ pts: [Pt]) -> [Pt]? {
        let wide = box(pts), size = max(wide.x, wide.y)
        guard min(wide.x, wide.y) / size >= 0.28 else { return nil }
        let tail = Int(Double(count) * 0.22)
        var best = Double.infinity, from = 0, to = count - 1
        for i in 0...tail {
            for j in (count - 1 - tail + i)...(count - 1) {
                let far = hypot(pts[i].x - pts[j].x, pts[i].y - pts[j].y) / size + 0.02 * Double(i + count - 1 - j)
                if far < best {
                    best = far
                    from = i
                    to = j
                }
            }
        }
        guard hypot(pts[from].x - pts[to].x, pts[from].y - pts[to].y) / size <= 0.65 else { return nil }
        let round = Array(resample(Array(pts[from...to]) + [pts[from]], count + 1).prefix(count))
        return round.count == count ? round : nil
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

    /// 1 is the same stroke, 0 is nothing like it. `b` is the shape, `a` is what was drawn.
    static func score(_ a: Prepared, _ b: Prepared) -> Double {
        // Squeezed another way costs a little.
        func odd(_ x: Form, _ y: Form) -> Double { 0.06 * abs(log(x.thin / y.thin)) }
        if b.closed, let shape = b.loop {
            guard let mine = a.loop else { return 0 }
            return max(0, compare(mine, shape, closed: true) - odd(mine, shape))
        }
        let plain = compare(a.plain, b.plain, closed: false)
        guard let mine = a.even, let shape = b.even else { return plain }
        return max(plain, compare(mine, shape, closed: false) - odd(mine, shape))
    }

    private static func compare(_ a: Form, _ b: Form, closed: Bool) -> Double {
        // A straight line has to be really straight. A long, winding shape gets more room.
        let ratio = min(a.length, b.length) / max(a.length, b.length)
        if ratio < (b.length < 1.1 ? 0.92 : 0.6) { return 0 }
        var best = Double.infinity
        for degrees in stride(from: -14.0, through: 14.0, by: 7.0) {
            let angle = degrees * .pi / 180
            let turned = rotate(a.points, angle)
            let ways = rotate(a.headings, angle)
            if closed {
                let backPoints = Array(turned.reversed())
                let backWays = ways.reversed().map { Pt(x: -$0.x, y: -$0.y) }
                for shift in stride(from: 0, to: count, by: 2) {
                    best = min(best, distance(turned, ways, b, shift, best))
                    best = min(best, distance(backPoints, backWays, b, shift, best))
                }
            } else {
                best = min(best, bend(turned, ways, b))
            }
        }
        return max(0, 1 - best / (0.32 + 0.10 * min(b.length, 4)))
    }

    static func match(_ stroke: [Pt], _ templates: [Template], strictness: Double, closest: Bool = false) -> Match? {
        guard let mine = prepare(stroke) else { return nil }
        var ranked: [Match] = []
        for template in templates {
            let top = template.strokes.map { score(mine, $0) }.max() ?? 0
            ranked.append(Match(shape: template.shape, score: top))
        }
        ranked.sort { $0.score > $1.score }
        if closest {
            guard let first = ranked.first, first.score >= 0.5 + 0.3 * strictness else { return nil }
            return first
        }
        guard let first = ranked.first, first.score >= 0.75 + 0.16 * strictness else { return nil }
        // When two shapes are nearly as likely, do nothing instead of guessing.
        if ranked.count > 1 && first.score - ranked[1].score < 0.03 + 0.05 * strictness { return nil }
        return first
    }

    /// The existing shape that a new one looks too much like, if there is one.
    static func clash(_ samples: [[Pt]], with shapes: [PadShape]) -> PadShape? {
        let mine = samples.compactMap { prepare($0) }
        for template in templates(shapes) {
            for a in mine {
                for b in template.strokes where score(a, b) > 0.80 { return template.shape }
            }
        }
        return nil
    }

    /// Two lines with the same number of points, so that one can turn into the other without crossing itself.
    /// A round shape may start anywhere, so the start that is nearest is used.
    static func pair(_ from: [Pt], _ to: [Pt]) -> (from: [Pt], to: [Pt]) {
        let a = resample(from), b = resample(to)
        guard a.count == count, b.count == count, let first = b.first, let last = b.last else { return (from, from) }
        let mine = form(a, closed: false).points, clean = form(b, closed: false).points
        let size = box(b)
        guard hypot(first.x - last.x, first.y - last.y) < 0.12 * max(size.x, size.y) else { return (a, b) }
        var best = (Double.infinity, 0, false)
        for back in [false, true] {
            for shift in 0..<count {
                var sum = 0.0
                for i in 0..<count {
                    let k = back ? (shift - i + 2 * count) % count : (shift + i) % count
                    sum += hypot(mine[i].x - clean[k].x, mine[i].y - clean[k].y)
                }
                if sum < best.0 { best = (sum, shift, back) }
            }
        }
        return (a, (0..<count).map { b[best.2 ? (best.1 - $0 + 2 * count) % count : (best.1 + $0) % count] })
    }

    /// The same line without the trembling, for people who like to see their own.
    static func smooth(_ pts: [Pt]) -> [Pt] {
        var out = resample(pts)
        guard out.count == count else { return pts }
        for _ in 0..<3 { out = calm(out) }
        return out
    }

    private static func rotate(_ pts: [Pt], _ angle: Double) -> [Pt] {
        if angle == 0 { return pts }
        let c = cos(angle), s = sin(angle)
        return pts.map { Pt(x: $0.x * c - $0.y * s, y: $0.x * s + $0.y * c) }
    }

    /// How far apart two points are, in place and in heading.
    @inline(__always)
    private static func apart(_ p: Pt, _ u: Pt, _ q: Pt, _ v: Pt) -> Double {
        let x = p.x - q.x, y = p.y - q.y
        return (x * x + y * y).squareRoot() + 0.16 * (1 - (u.x * v.x + u.y * v.y))
    }

    /// Point by point. Gives up early past the limit.
    private static func distance(_ pts: [Pt], _ ways: [Pt], _ b: Form, _ shift: Int, _ limit: Double) -> Double {
        let stop = limit * Double(count)
        var sum = 0.0
        for i in 0..<count {
            let k = (i + shift) % count
            sum += apart(pts[k], ways[k], b.points[i], b.headings[i])
            if sum > stop { return .infinity }
        }
        return sum / Double(count)
    }

    /// The same, but a corner may come a bit earlier or later than in the shape.
    private static func bend(_ pts: [Pt], _ ways: [Pt], _ b: Form) -> Double {
        let room = 6
        var before = [Double](repeating: .infinity, count: count), now = before
        for i in 0..<count {
            for k in 0..<count { now[k] = .infinity }
            for k in max(0, i - room)...min(count - 1, i + room) {
                let far = apart(pts[k], ways[k], b.points[i], b.headings[i])
                if i == 0 && k == 0 {
                    now[0] = 2 * far
                    continue
                }
                var least = Double.infinity
                if i > 0 { least = before[k] + far }
                if i > 0 && k > 0 { least = min(least, before[k - 1] + 2 * far) }
                if k > 0 { least = min(least, now[k - 1] + far) }
                now[k] = least
            }
            swap(&before, &now)
        }
        return before[count - 1] / Double(2 * count)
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

    /// C opens Claude, if this Mac has it.
    static var claude: PadShape? {
        let app = "/Applications/Claude.app"
        guard FileManager.default.fileExists(atPath: app), let c = ShapeLibrary.drawing("C") else { return nil }
        return PadShape(name: "C", samples: [c.points], action: PadAction(.open, app))
    }

    static var all: [PadShape] {
        basic + [claude].compactMap { $0 }
    }

    private static var basic: [PadShape] {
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
