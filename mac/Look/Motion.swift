import AppKit
import SwiftUI

/// A light tap in the trackpad when something clicks into place. You feel it while your finger is on the trackpad.
enum Haptic {
    enum Feel { case tick, line, done }
    /// Follows Ticks In The Trackpad.
    static var on = true
    private static var last = 0.0

    static func tap(_ feel: Feel = .tick, gap: Double = 0.025) {
        guard on, Pictures.folder == nil, !GlassPanel.ghost else { return }
        // Two at the same moment feel like one bad one.
        let now = ProcessInfo.processInfo.systemUptime
        guard now - last > gap else { return }
        last = now
        let pattern: NSHapticFeedbackManager.FeedbackPattern = feel == .tick ? .levelChange : feel == .line ? .alignment : .generic
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}

extension Theme {
    /// Drops into place with a little bounce, for things you just did.
    var bouncy: Animation? { motion ? .spring(response: 0.42, dampingFraction: 0.62) : nil }
    /// A calm glide for whole pages.
    var glide: Animation? { motion ? .spring(response: 0.52, dampingFraction: 0.88) : nil }
}

/// Comes up into its place. Things with a higher order follow a moment later, and below zero it is simply there.
struct Arrive: ViewModifier {
    @ObservedObject private var theme = Theme.shared
    let order: Int
    let rise: CGFloat
    let small: CGFloat
    @State private var here = false

    func body(content: Content) -> some View {
        let there = here || order < 0 || !theme.motion || Pictures.folder != nil
        return content
            .opacity(there ? 1 : 0)
            .offset(y: there ? 0 : rise)
            .scaleEffect(there ? 1 : small)
            .onAppear {
                guard !here else { return }
                withAnimation(theme.glide?.delay(Double(min(order, 14)) * 0.035)) { here = true }
            }
    }
}

/// Comes a little closer under the pointer.
struct Lifts: ViewModifier {
    @ObservedObject private var theme = Theme.shared
    let much: CGFloat
    @State private var over = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(over && theme.motion ? much : 1)
            .animation(theme.bouncy, value: over)
            .onHover { over = $0 }
    }
}

/// One wobble each time the value changes.
struct Pops<V: Equatable>: ViewModifier {
    @ObservedObject private var theme = Theme.shared
    let value: V
    let much: CGFloat
    @State private var big = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(big ? much : 1)
            .onChange(of: value) { _ in
                guard theme.motion else { return }
                withAnimation(.easeOut(duration: 0.09)) { big = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { withAnimation(theme.bouncy) { big = false } }
            }
    }
}

extension View {
    func arrive(_ order: Int = 0, rise: CGFloat = 18, from small: CGFloat = 0.985) -> some View { modifier(Arrive(order: order, rise: rise, small: small)) }
    func lifts(_ much: CGFloat = 1.04) -> some View { modifier(Lifts(much: much)) }
    func pops<V: Equatable>(_ value: V, _ much: CGFloat = 1.12) -> some View { modifier(Pops(value: value, much: much)) }
    /// A tap in the trackpad whenever this changes.
    func ticks<V: Equatable>(_ value: V, _ feel: Haptic.Feel = .tick) -> some View { onChange(of: value) { _ in Haptic.tap(feel) } }
}

// MARK: - What is behind Gimbal's own window

/// Drawn by Gimbal itself, and only moving while you look at the window.
struct BackdropView: View {
    @ObservedObject private var theme = Theme.shared
    @Environment(\.controlActiveState) private var active
    @Environment(\.paint) private var paint
    let kind: BackdropKind
    var moves = true
    /// The little samples show the same drawing, but smaller.
    var small = false
    @State private var began = Date()

    var body: some View {
        let still = !moves || !theme.motion || kind.stands || active == .inactive || Pictures.folder != nil
        // Twenty pictures a second is enough for something this slow.
        let painter = BackdropPainter(hot: theme.hot, warm: theme.warm, u: small ? 0.42 : 1)
        ZStack {
            // The big soft glow stands still, so it is drawn once.
            Canvas { context, size in painter.glow(kind, context, Double(size.width), Double(size.height)) }
            TimelineView(.animation(minimumInterval: small ? 1.0 / 12 : 1.0 / 20, paused: still)) { now in
                // Beside the main work, so scrolling and clicking never wait for it.
                Canvas(rendersAsynchronously: Pictures.folder == nil) { context, size in
                    painter.draw(kind, context, Double(size.width), Double(size.height), 6 + now.date.timeIntervalSince(began))
                }
            }
        }
        .background(paint ?? Ink.back)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct BackdropPainter {
    let hot: Color, warm: Color
    let u: Double

    private func rnd(_ n: Int) -> Double {
        let v = sin(Double(n) * 127.1 + 311.7) * 43758.5453
        return v - v.rounded(.down)
    }

    private func blob(_ g: GraphicsContext, _ color: Color, _ strength: Double, _ x: Double, _ y: Double, _ size: Double) {
        let middle = CGPoint(x: x, y: y)
        g.fill(Path(ellipseIn: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size)),
               with: .radialGradient(Gradient(colors: [color.opacity(strength), color.opacity(0)]), center: middle, startRadius: 0, endRadius: CGFloat(size / 2)))
    }

    private func dot(_ x: Double, _ y: Double, _ r: Double) -> CGRect { CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2) }

    /// The part that never moves.
    func glow(_ kind: BackdropKind, _ g: GraphicsContext, _ w: Double, _ h: Double) {
        guard kind != .plain, w > 4, h > 4 else { return }
        blob(g, hot, 0.30, w * 0.92, h * 0.06, w * 0.62)
        blob(g, warm, 0.20, w * 0.18, h * 1.02, w * 0.7)
    }

    func draw(_ kind: BackdropKind, _ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        guard kind != .plain, w > 4, h > 4 else { return }
        switch kind {
        case .plain: break
        case .glow: floor(g, w, h)
        case .sea: sea(g, w, h, t)
        case .aurora: aurora(g, w, h, t)
        case .stars: stars(g, w, h, t)
        case .orbits: orbits(g, w, h, t)
        case .silk: silk(g, w, h, t)
        case .embers: embers(g, w, h, t)
        case .snow: snow(g, w, h, t)
        case .warp: warp(g, w, h, t)
        case .grid: grid(g, w, h, t)
        case .rain: rain(g, w, h, t)
        }
    }

    private func floor(_ g: GraphicsContext, _ w: Double, _ h: Double) {
        let gap = 22 * u
        var path = Path()
        for x in stride(from: gap / 2, to: w, by: gap) { for y in stride(from: gap / 2, to: h, by: gap) { path.addEllipse(in: dot(x, y, 1.1 * u)) } }
        g.fill(path, with: .color(Ink.dot.opacity(0.2)))
    }

    /// Dots that rise and fall together. Dots of the same shade are one path, so it stays light.
    private func sea(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let gap = 24 * u, steps = 8
        var paths = [Path](repeating: Path(), count: steps + 1)
        for x in stride(from: gap / 2, to: w, by: gap) {
            for y in stride(from: gap / 2, to: h, by: gap) {
                let bend: Double = sin(y / (90 * u) - t * 0.5) * 1.6
                var v: Double = 0.5 + 0.5 * sin(x / (74 * u) + t * 0.8 + bend)
                v *= v
                paths[Int(v * Double(steps))].addEllipse(in: dot(x, y - v * 4 * u, (0.8 + 1.9 * v) * u))
            }
        }
        for (i, path) in paths.enumerated() {
            let v = Double(i) / Double(steps)
            g.fill(path, with: .color(i == 0 ? Ink.dot.opacity(0.4) : hot.opacity(0.14 + 0.55 * v)))
        }
    }

    private func aurora(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        for b in 0..<3 {
            let color = b == 1 ? warm : hot, k = Double(b)
            for i in 0..<90 {
                let x = (Double(i) + 0.5) / 90
                let slow: Double = sin(x * 5 + t * 0.28 + k * 2) * 0.09, quick: Double = sin(x * 11 - t * 0.2 + k) * 0.035
                let y: Double = h * (0.26 + k * 0.17 + slow + quick)
                let tall: Double = h * (0.24 + 0.09 * sin(x * 9 + t * 0.4 + k * 1.7))
                let strength: Double = max(0.02, 0.13 + 0.12 * sin(x * 17 + t * 0.6 + k * 3))
                let rect = CGRect(x: w * Double(i) / 90, y: y - tall, width: w / 90 + 0.5, height: tall)
                g.fill(Path(rect), with: .linearGradient(Gradient(stops: [.init(color: color.opacity(0), location: 0), .init(color: color.opacity(strength), location: 0.72), .init(color: color.opacity(0), location: 1)]), startPoint: rect.origin, endPoint: CGPoint(x: rect.minX, y: rect.maxY)))
            }
        }
    }

    private func stars(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        for i in 0..<170 {
            let far: Double = 0.3 + 0.7 * rnd(i * 3), went: Double = rnd(i) * w + t * 5 * far * u
            let x = went.truncatingRemainder(dividingBy: w), y = rnd(i + 500) * h
            let twinkle: Double = sin(t * (0.3 + rnd(i + 90)) + Double(i)), light: Double = 0.25 + 0.6 * abs(twinkle)
            g.fill(Path(ellipseIn: dot(x, y, 1.5 * far * u + 0.3)), with: .color((i % 7 == 0 ? warm : Ink.sand).opacity(light * far)))
        }
    }

    private func orbits(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let middle = CGPoint(x: w * 0.72, y: h * 0.44)
        for i in 0..<7 {
            let rx = (70 + Double(i) * 62) * u, ry = rx * 0.42
            var c = g
            c.translateBy(x: middle.x, y: middle.y)
            c.rotate(by: .degrees(-18 + Double(i) * 3))
            c.stroke(Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)), with: .color((i % 2 == 0 ? hot : warm).opacity(0.26)), lineWidth: 1)
            let a = t * (0.5 / (1 + Double(i) * 0.45)) + Double(i) * 1.9, x = cos(a) * rx, y = sin(a) * ry
            blob(c, hot, 0.5, x, y, 26 * u)
            c.fill(Path(ellipseIn: dot(x, y, (2 + Double(i) * 0.35) * u)), with: .color(i % 2 == 0 ? Ink.sand : warm))
        }
        blob(g, hot, 0.55, middle.x, middle.y, 90 * u)
        g.fill(Path(ellipseIn: dot(middle.x, middle.y, 9 * u)), with: .color(Ink.sand))
    }

    private func silk(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        for i in 0..<34 {
            let q = Double(i) / 33
            var path = Path()
            for k in 0...36 {
                let x = Double(k) / 36
                let wide: Double = 0.24 + 0.3 * sin(x * 3.1 - t * 0.24 + 1), sway: Double = sin(x * 4.2 + t * 0.32) * 0.17
                let y: Double = h * (0.52 + sway + (q - 0.5) * wide)
                if k == 0 { path.move(to: CGPoint(x: 0, y: y)) } else { path.addLine(to: CGPoint(x: x * w, y: y)) }
            }
            g.stroke(path, with: .color((q < 0.5 ? hot : warm).opacity(0.08 + 0.32 * sin(q * .pi))), lineWidth: 1)
        }
    }

    private func embers(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        for i in 0..<80 {
            let speed: Double = 0.02 + 0.04 * rnd(i + 20), life: Double = (rnd(i) + t * speed).truncatingRemainder(dividingBy: 1)
            let sway: Double = sin(t * 0.6 + Double(i)) * 18 * u
            let x: Double = rnd(i + 200) * w + sway, y: Double = h * (1.05 - 1.1 * life)
            let strength: Double = sin(life * Double.pi) * (0.35 + 0.6 * rnd(i + 60)), r: Double = (1 + 2.3 * rnd(i + 7)) * u
            if i % 4 == 0 { blob(g, hot, strength * 0.5, x, y, r * 12) }
            g.fill(Path(ellipseIn: dot(x, y, r)), with: .color((i % 3 == 0 ? Ink.sand : i % 3 == 1 ? hot : warm).opacity(strength)))
        }
    }

    private func snow(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        for i in 0..<120 {
            let far: Double = 0.35 + 0.65 * rnd(i + 11), fell: Double = rnd(i) * h + t * 22 * far * u
            let y: Double = fell.truncatingRemainder(dividingBy: h + 10) - 5
            let sway: Double = sin(t * 0.5 + Double(i)) * 16 * u, across: Double = rnd(i + 300) * w + sway + w
            let x: Double = across.truncatingRemainder(dividingBy: w)
            g.fill(Path(ellipseIn: dot(x, y, 2.3 * far * u)), with: .color(Ink.sand.opacity(0.16 + 0.5 * far)))
        }
    }

    private func warp(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let cx = w * 0.6, cy = h * 0.46, reach = hypot(w, h) * 0.6
        for i in 0..<130 {
            let a: Double = rnd(i) * 6.283, z: Double = (rnd(i + 40) + t * 0.05).truncatingRemainder(dividingBy: 1)
            let r: Double = z * z * reach, long: Double = 5 * u + r * 0.13
            var path = Path()
            path.move(to: CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r))
            path.addLine(to: CGPoint(x: cx + cos(a) * (r + long), y: cy + sin(a) * (r + long)))
            g.stroke(path, with: .color((i % 3 == 0 ? hot : i % 3 == 1 ? warm : Ink.sand).opacity(min(0.75, z * 1.4))),
                     style: StrokeStyle(lineWidth: (0.5 + z * 1.5) * u + 0.2, lineCap: .round))
        }
        blob(g, hot, 0.3, cx, cy, 150 * u)
    }

    private func grid(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let floor = h * 0.62, cx = w * 0.6
        blob(g, hot, 0.5, cx, floor, w * 0.5)
        var rays = Path()
        for i in -20...20 {
            rays.move(to: CGPoint(x: cx + Double(i) * w * 0.03, y: floor))
            rays.addLine(to: CGPoint(x: cx + Double(i) * w * 0.17, y: h))
        }
        g.stroke(rays, with: .color(hot.opacity(0.34)), lineWidth: 1)
        for i in 0..<12 {
            let step: Double = (t * 0.25).truncatingRemainder(dividingBy: 1), q: Double = (Double(i) + step) / 12
            let y: Double = floor + (h - floor) * pow(q, 2.2)
            g.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: w, y: y)) }, with: .color(hot.opacity(0.1 + 0.4 * q)), lineWidth: 1)
        }
        g.stroke(Path { $0.move(to: CGPoint(x: 0, y: floor)); $0.addLine(to: CGPoint(x: w, y: floor)) }, with: .color(warm.opacity(0.7)), lineWidth: 1.2)
    }

    private func rain(_ g: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let gap = 20 * u, rows = Int(h / gap) + 1
        var calm = Path()
        for c in 0...Int(w / gap) {
            let round: Double = Double(rows) * 2, ran: Double = rnd(c) * round + t * (3 + 5 * rnd(c + 50))
            let head: Double = ran.truncatingRemainder(dividingBy: round)
            for r in 0..<rows {
                let back = head - Double(r), v = back >= 0 && back < 9 ? 1 - back / 9 : 0
                let spot = dot((Double(c) + 0.5) * gap, (Double(r) + 0.5) * gap, (0.9 + 0.9 * v) * u)
                if v > 0 { g.fill(Path(ellipseIn: spot), with: .color((back < 1 ? Ink.sand : hot).opacity(0.15 + 0.65 * v))) } else { calm.addEllipse(in: spot) }
            }
        }
        g.fill(calm, with: .color(Ink.dot.opacity(0.35)))
    }
}

// MARK: - A row that goes on below

/// Puts its pieces beside each other, and starts a new line when one does not fit.
struct Wrap: Layout {
    var gap: CGFloat = 6

    private func lines(_ width: CGFloat, _ views: Subviews) -> (spots: [CGPoint], size: CGSize) {
        var spots: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, high: CGFloat = 0, widest: CGFloat = 0
        for view in views {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += high + gap
                high = 0
            }
            spots.append(CGPoint(x: x, y: y))
            x += size.width + gap
            high = max(high, size.height)
            widest = max(widest, x - gap)
        }
        return (spots, CGSize(width: widest, height: y + high))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { lines(proposal.width ?? 600, subviews).size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spots = lines(bounds.width, subviews).spots
        for (view, spot) in zip(subviews, spots) { view.place(at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), proposal: .unspecified) }
    }
}

/// Flat at the top, where it touches the edge of the screen, and round below.
struct UnevenPill: InsettableShape {
    var round: CGFloat
    var inset: CGFloat = 0
    var animatableData: CGFloat {
        get { round }
        set { round = newValue }
    }

    func inset(by amount: CGFloat) -> UnevenPill {
        var copy = self
        copy.inset += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let box = CGRect(x: rect.minX + inset, y: rect.minY, width: max(0, rect.width - inset * 2), height: max(0, rect.height - inset))
        let r = max(0, min(round - inset, box.height, box.width / 2))
        var path = Path()
        path.move(to: CGPoint(x: box.minX, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - r))
        path.addQuadCurve(to: CGPoint(x: box.maxX - r, y: box.maxY), control: CGPoint(x: box.maxX, y: box.maxY))
        path.addLine(to: CGPoint(x: box.minX + r, y: box.maxY))
        path.addQuadCurve(to: CGPoint(x: box.minX, y: box.maxY - r), control: CGPoint(x: box.minX, y: box.maxY))
        path.closeSubpath()
        return path
    }
}
