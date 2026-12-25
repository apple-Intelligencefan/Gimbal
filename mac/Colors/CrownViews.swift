import AppKit
import SwiftUI

/// The black piece around the camera. It grows out of the notch, or out of Gimbal's own pill, and tells what is going on.
struct CrownPill: View {
    @EnvironmentObject var model: ColorsModel
    @ObservedObject private var theme = Theme.shared
    let rest: (width: Double, height: Double)

    private enum Mood: Equatable { case rest, looking, found, words(String) }

    private var mood: Mood {
        if let text = model.message { return .words(text) }
        switch model.stage {
        case .aiming: return .looking
        case .pouring: return .found
        default: return .rest
        }
    }

    private var size: CGSize {
        switch mood {
        case .rest: return CGSize(width: rest.width, height: rest.height)
        case .looking: return CGSize(width: rest.width + Crown.wider, height: rest.height + Crown.hang)
        case .found: return CGSize(width: rest.width + Crown.wider * 0.6, height: rest.height + Crown.hang)
        case .words(let text): return CGSize(width: max(rest.width + 60, Double(text.count) * 7.6 + 76), height: rest.height + Crown.hang)
        }
    }

    /// A real notch is always there. Gimbal's pill steps aside, so that you see nothing but the color.
    private var gone: Bool {
        if case .island = model.crown { return mood == .rest && model.stage == .result }
        return false
    }

    var body: some View {
        let shape = UnevenPill(round: mood == .rest ? 11 : 24)
        ZStack(alignment: .bottom) {
            Color.black
            Group {
                switch mood {
                case .rest: Color.clear.frame(height: 1)
                case .looking: looking.transition(.opacity)
                case .found: found.transition(.scale(scale: 0.6).combined(with: .opacity))
                case .words(let text): Text(text).font(.system(size: 13.5, weight: .semibold)).foregroundColor(.white).lineLimit(1).id(text).transition(.opacity)
                }
            }
            .frame(height: Crown.hang).padding(.horizontal, 16)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .offset(y: gone ? -size.height - 4 : 0)
        .animation(theme.bouncy, value: mood)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }

    private var progress: Double {
        if case .holding(let p) = model.moment { return p }
        return 0
    }

    private var looking: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle().fill(model.live.color).frame(width: 18, height: 18)
                Canvas { context, size in
                    for i in 0..<16 {
                        let a = Double(i) / 16 * 2 * Double.pi - Double.pi / 2, on = Double(i) / 16 < progress
                        let d = on ? 3.4 : 2.2, r = Double(size.width) / 2 - 2
                        let x = Double(size.width) / 2 + cos(a) * r, y = Double(size.height) / 2 + sin(a) * r
                        context.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)), with: .color(on ? theme.hot : Color.white.opacity(0.35)))
                    }
                }
                .frame(width: 31, height: 31)
            }
            Text(status).font(.system(size: 13.5, weight: .semibold)).foregroundColor(.white).lineLimit(1)
            Spacer(minLength: 0)
            if progress > 0 {
                Text("\(Int(progress * 100))%").font(.system(size: 13, weight: .bold).monospacedDigit()).foregroundColor(theme.hot)
            } else {
                Text("#" + model.live.hex).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundColor(Color.white.opacity(0.6))
            }
        }
    }

    private var status: String {
        switch model.moment {
        case .room: return "One Moment"
        case .takeAway: return "Take It Away"
        case .tooClose: return "Too Close"
        case .tooFar: return "Closer"
        case .holding: return "Hold Still"
        case .noPaper: return "White Paper"
        case .glare: return "Too Bright"
        case .waiting where model.learning: return "White Paper"
        default: return "Looking"
        }
    }

    private var found: some View {
        HStack(spacing: 9) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 18, weight: .bold)).foregroundStyle(.black, model.tint.color)
            Text("#" + model.tint.hex).font(.system(size: 14.5, weight: .bold, design: .monospaced)).foregroundColor(.white)
        }
    }
}

/// Slow waves out of the place where the camera is, in the color that it sees.
struct CrownWaves: View {
    @ObservedObject private var theme = Theme.shared
    let crown: Crown
    let color: Color

    var body: some View {
        if theme.motion {
            TimelineView(.periodic(from: .now, by: 1.0 / 30)) { now in
                Canvas { context, size in draw(context, Double(size.width), Double(size.height), now.date.timeIntervalSinceReferenceDate) }
            }
        }
    }

    private func draw(_ context: GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let mouth = crown.mouth(h)
        for i in 0..<5 {
            let part: Double = (t / 5 + Double(i) / 5).truncatingRemainder(dividingBy: 1), far: Double = part * w * 0.62
            var path = Path()
            if mouth.width > 0 {
                // The same shape as the black piece, only larger and larger.
                let wide = mouth.width + far * 2, tall = mouth.y + far
                path = UnevenPill(round: CGFloat(24 + far)).path(in: CGRect(x: w / 2 - wide / 2, y: -20, width: wide, height: tall + 20))
            } else {
                let r = (crown.isAway ? 120 : 26) + far
                path.addEllipse(in: CGRect(x: w / 2 - r, y: mouth.y - r, width: r * 2, height: r * 2))
            }
            context.stroke(path, with: .color(color.opacity(0.36 * (1 - part))), lineWidth: 3 + part * 10)
        }
        guard case .webcam = crown else { return }
        // Dots that climb to the lens, so you see where to hold it.
        for i in 0..<5 {
            let lit: Double = 0.5 + 0.5 * sin(t * 4 + Double(i) * 0.9), r: Double = 2.4 + 1.6 * lit
            context.fill(Path(ellipseIn: CGRect(x: w / 2 - r, y: 12 + Double(i) * 12 - r, width: r * 2, height: r * 2)), with: .color(theme.hot.opacity(0.25 + 0.75 * lit)))
        }
    }
}

extension NSScreen {
    private var number: CGDirectDisplayID? { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID }
    var isBuiltIn: Bool { number.map { CGDisplayIsBuiltin($0) != 0 } ?? false }

    /// The one with the camera: the Mac's own, or a display that has a camera with its name.
    static func withCamera(_ name: String) -> NSScreen? {
        screens.first { $0.isBuiltIn } ?? screens.first { !$0.localizedName.isEmpty && name.localizedCaseInsensitiveContains($0.localizedName) } ?? main ?? screens.first
    }

    /// Looks what is at the top of this screen.
    func crown(_ config: Config, camera: String, ownCamera: Bool) -> Crown {
        var facts = Crown.Facts()
        facts.ownScreen = isBuiltIn
        facts.ownCamera = ownCamera
        facts.camera = camera
        facts.screen = localizedName
        facts.bar = Double(max(22, frame.maxY - visibleFrame.maxY))
        if safeAreaInsets.top > 0, let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea {
            facts.notch = Double(right.minX - left.maxX)
            facts.bar = Double(safeAreaInsets.top)
        }
        // Gimbal's own pill hangs on one screen only.
        if config.isOn(.island), self == (NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first) { facts.island = config.parts.island.width }
        return Crown.find(facts)
    }
}
