import AppKit
import SwiftUI

/// Three rings of dots that turn inside each other, like a real gimbal.
/// art/make_installer.py draws the same rings for the installer. Keep the two alike.
struct RingsView: View {
    @EnvironmentObject var model: SettingsModel
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var began = Date()
    /// Seconds for one full loop.
    var loop = 14.0

    private struct Dot {
        var x: Double
        var y: Double
        var z: Double
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 40, paused: still)) { timeline in
            let time: Double = still ? 8 : timeline.date.timeIntervalSince(began)
            Canvas { context, size in draw(context, size, time) }
        }
        .accessibilityHidden(true)
    }

    private static func turnX(_ p: Dot, _ a: Double) -> Dot {
        Dot(x: p.x, y: p.y * cos(a) - p.z * sin(a), z: p.y * sin(a) + p.z * cos(a))
    }

    private static func turnY(_ p: Dot, _ a: Double) -> Dot {
        Dot(x: p.x * cos(a) + p.z * sin(a), y: p.y, z: -p.x * sin(a) + p.z * cos(a))
    }

    private static func dots(_ phase: Double) -> [Dot] {
        let turn = Double.pi * phase
        var out: [Dot] = []
        let radii: [Double] = [1.0, 0.76, 0.52]
        let counts: [Int] = [60, 46, 32]
        for ring in 0..<3 {
            for i in 0..<counts[ring] {
                let t = 2 * Double.pi * Double(i) / Double(counts[ring])
                var p = Dot(x: radii[ring] * cos(t), y: radii[ring] * sin(t), z: 0)
                if ring == 2 { p = turnX(p, turn + 0.3) }
                if ring >= 1 { p = turnY(p, turn + 1.1) }
                p = turnX(p, turn + 0.5)
                out.append(turnY(turnX(p, 0.35), 0.45))
            }
        }
        return out.sorted { $0.z < $1.z }
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        // The dots fly in from outside and settle into the rings.
        let t = min(1, max(0, time / 1.6))
        let arrive = 1 - pow(1 - t, 3)
        let room = Double(min(size.width, size.height))
        let radius = room * 0.36 * (2.2 - 1.2 * arrive)

        // One wave of light runs outwards over the floor of dots, once per loop.
        let gap = 18.0
        let reach = Double(size.width) * 0.55
        let front = (time / loop * 3).truncatingRemainder(dividingBy: 1) * reach * 1.25
        var y = gap / 2
        while y < Double(size.height) {
            var x = gap / 2
            while x < Double(size.width) {
                let far = hypot(x - Double(middle.x), y - Double(middle.y))
                let onWave: Double = max(0, 1 - abs(far - front) / (gap * 2.2))
                let nearby: Double = max(0, 1 - far / (reach * 1.15))
                let lit = onWave * nearby
                let r = 1.1 + 1.7 * lit
                let color = lit > 0.02 ? model.hot.opacity(0.35 + 0.6 * lit) : Ink.dot.opacity(0.4)
                spot(context, x, y, r, color)
                x += gap
            }
            y += gap
        }

        var ballDrawn = false
        func ball() {
            let r = radius * 0.15 * arrive
            for (grow, strength) in [(2.0, 0.10), (1.6, 0.16), (1.3, 0.25)] {
                spot(context, Double(middle.x), Double(middle.y), r * grow, model.hot.opacity(strength))
            }
            spot(context, Double(middle.x), Double(middle.y), r, Ink.sand)
            ballDrawn = true
        }
        for dot in RingsView.dots(time / loop) {
            if dot.z > 0 && !ballDrawn { ball() }
            let near = (dot.z + 1) / 2
            let lens = 1 / (1 - dot.z * 0.22)
            let r = radius * (0.012 + 0.026 * near)
            let color = near < 0.5 ? model.warm.opacity(0.2 + near * 1.1) : Color(nsColor: model.palette.mix(near * 2 - 1))
            let x = Double(middle.x) + dot.x * radius * lens
            let y = Double(middle.y) - dot.y * radius * lens
            if near > 0.7 { spot(context, x, y, r * 2.1, model.hot.opacity(0.14 * arrive)) }
            spot(context, x, y, r, color.opacity(arrive))
        }
        if !ballDrawn { ball() }
    }

    private func spot(_ context: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ color: Color) {
        let box = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
        context.fill(Path(ellipseIn: box), with: .color(color))
    }
}

/// The lit arc from the app icon, small enough to sit beside a title.
struct LogoMark: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        Canvas { context, size in
            let c = Double(min(size.width, size.height)) / 2
            for i in 0..<9 {
                let t = Double(i) / 8
                let angle = (200 - 250 * t) * Double.pi / 180
                let r = c * (0.09 + 0.10 * t)
                let x = c + c * 0.76 * cos(angle), y = c - c * 0.76 * sin(angle)
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(Color(nsColor: model.palette.mix(t))))
            }
            let r = c * 0.26
            context.fill(Path(ellipseIn: CGRect(x: c - r, y: c - r, width: r * 2, height: r * 2)), with: .color(Ink.sand))
        }
        .accessibilityHidden(true)
    }
}

/// A small trackpad that shows where the finger goes.
struct PadDemo: View {
    @EnvironmentObject var model: SettingsModel
    @Environment(\.accessibilityReduceMotion) private var still
    let move: PadMove
    let key: String

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { timeline in
            let time: Double = still ? 0.9 : timeline.date.timeIntervalSinceReferenceDate
            let fingers = PadDemo.fingers(move, time)
            VStack(spacing: 14) {
                ZStack {
                    DotField(color: model.hot, gap: 13, fingers: fingers).padding(8)
                    GeometryReader { box in
                        zone(box.size)
                        ForEach(Array(fingers.enumerated()), id: \.offset) { _, f in
                            Circle().fill(Ink.sand)
                                .frame(width: PadDemo.size(move, time), height: PadDemo.size(move, time))
                                .shadow(color: model.hot, radius: 8)
                                .position(x: CGFloat(f.x) * box.size.width, y: CGFloat(1 - f.y) * box.size.height)
                        }
                    }
                }
                .frame(width: 264, height: 168)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.back))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(model.warm.opacity(0.6), lineWidth: 1.5))
                cap(time)
            }
        }
        .accessibilityHidden(true)
    }

    private func cap(_ time: Double) -> some View {
        // For steps without a finger the key itself shows the rhythm.
        let down = move != .none || time.truncatingRemainder(dividingBy: 1.8) < 1.1
        return Text(key).font(.system(size: 13, weight: .bold))
            .foregroundColor(down ? Ink.back : Ink.sand)
            .padding(.horizontal, 16).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(down ? model.hot : Ink.raised))
            .scaleEffect(down ? 0.96 : 1)
    }

    @ViewBuilder private func zone(_ size: CGSize) -> some View {
        let w = size.width, h = size.height
        let box: CGRect? = {
            switch move {
            case .left: return CGRect(x: 6, y: 6, width: w * 0.13, height: h - 12)
            case .right: return CGRect(x: w - w * 0.13 - 6, y: 6, width: w * 0.13, height: h - 12)
            case .bottom: return CGRect(x: 6, y: h - h * 0.2 - 6, width: w - 12, height: h * 0.2)
            case .row, .rest: return CGRect(x: 6, y: 6, width: w - 12, height: h * 0.2)
            default: return nil
            }
        }()
        if let box = box {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(model.hot.opacity(0.10))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(model.hot.opacity(0.5)))
                .frame(width: box.width, height: box.height)
                .position(x: box.midX, y: box.midY)
        }
    }

    private static func size(_ move: PadMove, _ time: Double) -> CGFloat {
        let beat = time.truncatingRemainder(dividingBy: 1.6)
        switch move {
        case .rest: return 18 + CGFloat(min(beat, 0.8)) * 12
        case .press, .two: return beat < 0.3 ? 28 : 18
        default: return 20
        }
    }

    private static func fingers(_ move: PadMove, _ time: Double) -> [Pt] {
        let wave = 0.5 - 0.5 * cos(time * 2)
        let round = time * 2.4
        let beat = time.truncatingRemainder(dividingBy: 1.6)
        switch move {
        case .none: return []
        case .left: return [Pt(x: 0.085, y: 0.2 + 0.6 * wave)]
        case .right: return [Pt(x: 0.915, y: 0.2 + 0.6 * wave)]
        case .bottom: return [Pt(x: 0.12 + 0.76 * wave, y: 0.135)]
        case .row: return [Pt(x: 0.15 + 0.7 * wave, y: 0.865)]
        case .rest: return [Pt(x: 0.5, y: 0.865)]
        case .draw: return [Pt(x: 0.5 + 0.16 * cos(round), y: 0.48 + 0.24 * sin(round))]
        case .circle: return [Pt(x: 0.5 + 0.2 * cos(-round), y: 0.5 + 0.3 * sin(-round))]
        case .press: return [Pt(x: 0.5, y: 0.5)]
        case .two: return beat < 0.5 ? [Pt(x: 0.43, y: 0.5), Pt(x: 0.57, y: 0.54)] : []
        }
    }
}
