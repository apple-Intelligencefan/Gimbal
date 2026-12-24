import CoreGraphics
import Foundation

/// The pen that the newer wallpapers are drawn with. The same small set of tools exists in the design page and on Windows,
/// so one drawing looks the same everywhere.
final class Pen {
    /// A color of the palette.
    struct Ink {
        let tone: Painter.Tone
        func to(_ o: Ink, _ t: Double) -> Ink { Ink(tone: tone.to(o.tone, t)) }
        func at(_ a: Double) -> CGColor { tone.at(a) }
    }

    let g: CGContext, W: Double, H: Double, u: Double, dark: Bool
    let top: Ink, mid: Ink, glow: Ink, near: Ink, acc: Ink, sun: Ink
    let white = Ink(tone: .white), black = Ink(tone: Painter.Tone("000000"))
    private let seed: Double
    private var state: UInt32
    private let space = CGColorSpace(name: CGColorSpace.sRGB)
    private var path = CGMutablePath()
    private var points: [CGPoint] = []

    init(_ context: CGContext, _ wall: WallID, _ width: Double, _ height: Double) {
        g = context
        W = width
        H = height
        u = height / 100
        let p = Painter.palettes[wall.palette]
        dark = p.dark
        top = Ink(tone: p.top)
        mid = Ink(tone: p.mid)
        glow = Ink(tone: p.glow)
        near = Ink(tone: p.near)
        acc = Ink(tone: p.accent)
        sun = Ink(tone: p.sun)
        seed = Double(wall.seed)
        state = UInt32(truncatingIfNeeded: wall.seed * 7919 + wall.palette * 131 + wall.motif * 17 + 1)
    }

    // MARK: Numbers

    func r() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t = t ^ (t &+ ((t ^ (t >> 7)) &* (t | 61)))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    func each(_ count: Double, _ act: (Double) -> Void) {
        var i = 0.0
        while i < count {
            act(i)
            i += 1
        }
    }

    func hash(_ x: Double, _ y: Double) -> Double {
        let v = sin(x * 12.9898 + y * 78.233 + seed * 3.7) * 43758.5453
        return v - v.rounded(.down)
    }

    func mod(_ a: Double, _ b: Double) -> Double { a - b * (a / b).rounded(.down) }

    func waves(_ count: Int, _ rough: Double) -> (Double) -> Double {
        var list: [(f: Double, shift: Double, size: Double)] = []
        for i in 0..<count {
            let f = 0.6 + pow(1.85, Double(i)) * (0.8 + r() * 0.5)
            list.append((f, r() * 6.283185, pow(rough, Double(i))))
        }
        let total = list.reduce(0) { $0 + $1.size }
        return { x in
            var sum = 0.0
            for w in list { sum += sin(x * w.f * 6.283185 + w.shift) * w.size }
            return sum / total
        }
    }

    func sharp(_ f: @escaping (Double) -> Double, _ much: Double) -> (Double) -> Double { { x in -abs(f(x)) * much + 0.4 } }

    // MARK: Light

    private let everywhere: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

    private func colors(_ stops: [(Double, CGColor)]) -> CGGradient? {
        CGGradient(colorsSpace: space, colors: stops.map { $0.1 } as CFArray, locations: stops.map { CGFloat($0.0) })
    }

    private func straight(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ stops: [(Double, CGColor)]) {
        guard let blend = colors(stops) else { return }
        g.drawLinearGradient(blend, start: CGPoint(x: x0, y: y0), end: CGPoint(x: x1, y: y1), options: everywhere)
    }

    func cover2(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ a: CGColor, _ b: CGColor) { straight(x0, y0, x1, y1, [(0, a), (1, b)]) }

    func cover3(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ a: CGColor, _ o: Double, _ b: CGColor, _ c: CGColor) {
        straight(x0, y0, x1, y1, [(0, a), (o, b), (1, c)])
    }

    func shine(_ x: Double, _ y: Double, _ radius: Double, _ a: CGColor, _ o: Double, _ b: CGColor, _ c: CGColor) {
        guard radius > 0, let blend = colors([(0, a), (o, b), (1, c)]) else { return }
        let middle = CGPoint(x: x, y: y)
        g.drawRadialGradient(blend, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(radius), options: [])
    }

    func sky(_ horizon: Double) {
        let low = mid.to(glow, 0.8).at(1)
        straight(0, 0, 0, H, [(0, top.at(1)), (horizon * 0.62, mid.at(1)), (horizon, low), (1, low)])
    }

    func add(_ on: Bool) { g.setBlendMode(on ? .plusLighter : .normal) }

    // MARK: Shapes

    func dot(_ x: Double, _ y: Double, _ radius: Double, _ color: CGColor) { oval(x, y, radius, radius, 0, color) }

    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ turn: Double, _ color: CGColor) {
        guard rx > 0, ry > 0 else { return }
        g.setFillColor(color)
        g.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    func ring(_ x: Double, _ y: Double, _ radius: Double, _ wide: Double, _ color: CGColor) {
        g.setStrokeColor(color)
        g.setLineWidth(CGFloat(wide))
        g.strokeEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func round(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double) -> CGPath {
        let rect = CGRect(x: x, y: y, width: max(0, w), height: max(0, h)), corner = CGFloat(min(radius, w / 2, h / 2))
        return radius > 0 && corner > 0 ? CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil) : CGPath(rect: rect, transform: nil)
    }

    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double, _ color: CGColor) {
        g.setFillColor(color)
        g.addPath(round(x, y, w, h, radius))
        g.fillPath()
    }

    func outline(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radius: Double, _ wide: Double, _ color: CGColor) {
        g.setStrokeColor(color)
        g.setLineWidth(CGFloat(wide))
        g.addPath(round(x, y, w, h, radius))
        g.strokePath()
    }

    func stars(_ count: Double, _ low: Double, _ strength: Double) {
        let color = dark ? white : acc
        each(count) { _ in
            let x = r() * W
            let y = pow(r(), 1.4) * low
            let size = (0.05 + r() * r() * 0.22) * u
            dot(x, y, size, color.at(strength * (0.25 + r() * 0.75)))
        }
    }

    // MARK: A path of your own

    func start() {
        path = CGMutablePath()
        points = []
    }

    func go(_ x: Double, _ y: Double) {
        path.move(to: CGPoint(x: x, y: y))
        points.append(CGPoint(x: x, y: y))
    }

    func on(_ x: Double, _ y: Double) {
        if path.isEmpty { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
        points.append(CGPoint(x: x, y: y))
    }

    func curve(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) { path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy)) }
    func shut() { path.closeSubpath() }
    func circle(_ x: Double, _ y: Double, _ radius: Double) { path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)) }

    func arc(_ x: Double, _ y: Double, _ radius: Double, _ from: Double, _ to: Double) {
        each(33) { i in
            let a = from + (to - from) * i / 32
            on(x + cos(a) * radius, y + sin(a) * radius)
        }
    }

    func fill(_ color: CGColor) {
        g.setFillColor(color)
        g.addPath(path)
        g.fillPath()
    }

    private func inside(_ act: () -> Void) {
        guard !path.isEmpty else { return }
        g.saveGState()
        g.addPath(path)
        g.clip()
        act()
        g.restoreGState()
    }

    func fillBlend(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ a: CGColor, _ b: CGColor) {
        inside { straight(x0, y0, x1, y1, [(0, a), (1, b)]) }
    }

    func fillShine(_ x: Double, _ y: Double, _ radius: Double, _ a: CGColor, _ o: Double, _ b: CGColor, _ c: CGColor) {
        guard let blend = colors([(0, a), (o, b), (1, c)]) else { return }
        let middle = CGPoint(x: x, y: y)
        inside { g.drawRadialGradient(blend, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(radius), options: everywhere) }
    }

    /// From the line you drew down to `y`, so a line in front hides the one behind it.
    func fillDown(_ y: Double, _ color: CGColor) {
        guard let first = points.first, let last = points.last else { return }
        let whole = CGMutablePath()
        whole.addLines(between: points)
        whole.addLine(to: CGPoint(x: last.x, y: CGFloat(y)))
        whole.addLine(to: CGPoint(x: first.x, y: CGFloat(y)))
        whole.closeSubpath()
        g.setFillColor(color)
        g.addPath(whole)
        g.fillPath()
    }

    func line(_ wide: Double, _ color: CGColor) {
        g.setStrokeColor(color)
        g.setLineWidth(CGFloat(wide))
        g.setLineCap(.round)
        g.setLineJoin(.round)
        g.addPath(path)
        g.strokePath()
    }

    func hill(_ y: Double, _ size: Double, _ f: (Double) -> Double) {
        crest(y, size, f, from: H)
        on(W, H)
        shut()
    }

    func crest(_ y: Double, _ size: Double, _ f: (Double) -> Double) { crest(y, size, f, from: nil) }

    private func crest(_ y: Double, _ size: Double, _ f: (Double) -> Double, from low: Double?) {
        start()
        if let low = low { go(0, low) }
        each(361) { i in on(W * i / 360, y + f(i / 360) * size) }
    }

    // MARK: Turning

    func push(_ x: Double, _ y: Double, _ turn: Double) {
        g.saveGState()
        g.translateBy(x: CGFloat(x), y: CGFloat(y))
        g.rotate(by: CGFloat(turn))
    }

    func pop() { g.restoreGState() }

    func clip() {
        g.addPath(path)
        g.clip()
    }
}
