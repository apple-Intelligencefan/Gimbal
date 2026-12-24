import SwiftUI

extension Tint {
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
}

/// The color runs out of the camera and covers the screen.
struct PourView: View {
    static let length = 1.7
    let tint: Tint
    let kind: Pour
    let from: Date
    /// The paint comes out of the camera, wherever that is.
    var crown = Crown.webcam
    /// Only for pictures: one moment that stands still.
    var frozen: Double?

    var body: some View {
        if let t = frozen {
            Canvas { context, size in PourView.paint(&context, size, tint, kind, crown, t) }
        } else {
            TimelineView(.animation) { now in
                Canvas { context, size in PourView.paint(&context, size, tint, kind, crown, now.date.timeIntervalSince(from) / PourView.length) }
            }
        }
    }

    private static func ease(_ t: Double) -> Double {
        let x = min(1, max(0, t))
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }

    private static func paint(_ context: inout GraphicsContext, _ size: CGSize, _ tint: Tint, _ kind: Pour, _ crown: Crown, _ t: Double) {
        let mouth = crown.mouth(Double(size.height))
        let color = GraphicsContext.Shading.color(tint.color)
        guard t < 1 else {
            context.fill(Path(CGRect(origin: .zero, size: size)), with: color)
            return
        }
        switch kind {
        case .dots: dots(&context, size, color, mouth.y, t)
        case .rings: rings(&context, size, tint, mouth.y, t)
        // Nothing can run down from a camera that is somewhere else, so it grows out of the ring.
        default: if crown.isAway { rings(&context, size, tint, mouth.y, t) } else { liquid(&context, size, tint, max(70, mouth.width * 0.8), t) }
        }
    }

    /// Paint that runs down, first in the middle, with waves and drops at its edge.
    private static func liquid(_ context: inout GraphicsContext, _ size: CGSize, _ tint: Tint, _ mouth: Double, _ t: Double) {
        let w = Double(size.width), h = Double(size.height)
        func edge(_ x: Double) -> Double {
            // First only as wide as the camera's own place, and then to both sides.
            let off = max(0, abs(x - w / 2) - mouth / 2) / (w / 2)
            let own = ease((t - pow(off, 0.7) * 0.32) / 0.68)
            let calm = 1 - own
            // Narrow streams run ahead of the rest.
            let stream = pow(max(0, sin(x / w * 23 + 1.3) * 0.6 + sin(x / w * 41) * 0.4), 3) * 0.24 * sin(own * .pi)
            let wave = (sin(x / 70 + t * 13) + sin(x / 31 - t * 17) * 0.4) * 13 * calm * min(1, own * 9)
            return own * h * 1.05 + stream * h + wave
        }
        func shape(_ lead: Double) -> Path {
            var path = Path()
            path.move(to: .zero)
            for x in stride(from: 0.0, through: w + 8, by: 8) { path.addLine(to: CGPoint(x: x, y: edge(x) + lead * sin(min(1, t) * .pi))) }
            path.addLine(to: CGPoint(x: w + 8, y: 0))
            path.closeSubpath()
            return path
        }
        // Two thinner layers go first, so it looks like it has depth.
        context.fill(shape(74), with: .color(tint.color.opacity(0.28)))
        context.fill(shape(36), with: .color(tint.color.opacity(0.5)))
        context.fill(shape(0), with: .color(tint.color))
        for i in 0..<9 {
            let x = w * (0.09 + 0.103 * Double(i)) + sin(Double(i) * 9) * 26
            let start = 0.1 + 0.05 * Double((i * 5) % 9)
            let fall = (t - start) / 0.42
            guard fall > 0, fall < 1 else { continue }
            let r = 7 + Double((i * 7) % 5) * 3, y = edge(x) + 30 + fall * fall * h * 0.5
            context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 1.25, width: r * 2, height: r * 2.5)), with: .color(tint.color))
        }
    }

    /// Gimbal's own dots, growing until they touch.
    private static func dots(_ context: inout GraphicsContext, _ size: CGSize, _ color: GraphicsContext.Shading, _ from: Double, _ t: Double) {
        let step = max(26, Double(size.width) / 46), far = hypot(Double(size.width) / 2, Double(size.height) - from)
        var path = Path()
        for r in 0...Int(Double(size.height) / step) {
            for c in 0...Int(Double(size.width) / step) {
                let x = (Double(c) + 0.5) * step, y = (Double(r) + 0.5) * step
                let away = hypot(x - Double(size.width) / 2, y - from) / far
                let own = ease((t - away * 0.62) / 0.36)
                guard own > 0 else { continue }
                // Half the diagonal of a square covers its corners as well.
                let d = step * 1.46 * own
                path.addEllipse(in: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
            }
        }
        context.fill(path, with: color)
    }

    /// Waves around the camera, like a stone in water.
    private static func rings(_ context: inout GraphicsContext, _ size: CGSize, _ tint: Tint, _ from: Double, _ t: Double) {
        let far = hypot(Double(size.width) / 2, Double(size.height) - from) * 1.05, middle = CGPoint(x: Double(size.width) / 2, y: from)
        func circle(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: middle.x - r, y: middle.y - r, width: r * 2, height: r * 2)) }
        for i in 1...4 {
            let own = ease(t * 1.35 + 0.1 - 0.05 * Double(4 - i) * 0.6) * far + Double(i) * 34 * sin(min(1, t) * .pi)
            context.stroke(circle(own), with: .color(tint.color.opacity(0.75 - Double(i) * 0.15)), lineWidth: 13 - Double(i) * 2)
        }
        context.fill(circle(ease(t * 1.12) * far), with: .color(tint.color))
    }
}
