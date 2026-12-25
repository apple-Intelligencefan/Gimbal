import AppKit
import SwiftUI

enum Ink {
    static let back = Color(nsColor: Palette.ink)
    static let panel = Color(nsColor: Palette.panel)
    static let raised = Color(nsColor: Palette.raised)
    static let sand = Color(nsColor: Palette.sand)
    static let muted = Color(nsColor: Palette.muted)
    static let dot = Color(nsColor: Palette.dot)
    static let veil = Color(nsColor: Palette.veil)
}

/// The colors and the kind of glass that every window of Gimbal uses.
final class Theme: ObservableObject {
    static let shared = Theme()
    @Published var glass = GlassLook()
    @Published var hot = Color(nsColor: Palette(Look()).hot)
    @Published var warm = Color(nsColor: Palette(Look()).warm)
    @Published var motion = true
    @Published private(set) var skins: [SkinPlace: Skin] = [:]
    private var look = Look()

    /// Each part looks this up for itself, so changing one part draws only that part again.
    func skin(_ place: SkinPlace) -> Skin { skins[place] ?? Skin() }

    func adopt(_ config: Config) {
        if look != config.look {
            look = config.look
            let palette = Palette(config.look)
            hot = Color(nsColor: palette.hot)
            warm = Color(nsColor: palette.warm)
        }
        if glass != config.parts.glass { glass = config.parts.glass }
        Haptic.on = config.switches.haptics
        let all = Dictionary(uniqueKeysWithValues: SkinPlace.allCases.map { ($0, config.skin(of: $0)) })
        if skins != all {
            skins = all
            GlassPanel.dress()
        }
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let wanted = config.switches.animations && !calm
        if motion != wanted { motion = wanted }
    }

    var spring: Animation? { motion ? .spring(response: 0.32, dampingFraction: 0.78) : nil }
    var quick: Animation? { motion ? .easeOut(duration: 0.16) : nil }
}

/// The blur of whatever is behind the window.
struct BlurBack: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var inside = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.state = .active
        view.isEmphasized = false
        view.material = material
        view.blendingMode = inside ? .withinWindow : .behindWindow
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        if view.material != material { view.material = material }
        let name: NSAppearance.Name = context.environment.colorScheme == .dark ? .vibrantDark : .vibrantLight
        if view.appearance?.name != name { view.appearance = NSAppearance(named: name) }
    }
}

/// The color you chose for a part. nil means the normal light or dark glass.
private struct PaintKey: EnvironmentKey { static let defaultValue: Color? = nil }

extension EnvironmentValues {
    var paint: Color? {
        get { self[PaintKey.self] }
        set { self[PaintKey.self] = newValue }
    }
}

/// Gives a part its own light, dark or color, and changes it at once when you choose something else.
struct Skinned<Content: View>: View {
    @ObservedObject private var theme = Theme.shared
    let place: SkinPlace
    @ViewBuilder let content: Content

    var body: some View { content.environment(\.paint, theme.skin(place).paint.map { Color(nsColor: $0) }) }
}

/// The same for a whole window of its own.
struct Dress: ViewModifier {
    @ObservedObject private var theme = Theme.shared
    let place: SkinPlace

    private var scheme: ColorScheme? {
        let skin = theme.skin(place)
        switch skin.mode {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        case .color: return skin.needsWhite ? .dark : .light
        }
    }

    func body(content: Content) -> some View {
        content.environment(\.paint, theme.skin(place).paint.map { Color(nsColor: $0) }).preferredColorScheme(scheme)
    }
}

extension View {
    func dressed(_ place: SkinPlace) -> some View { modifier(Dress(place: place)) }
}

/// Liquid Glass. macOS 26 brings its own; on older versions Gimbal draws it: a blur, a sheen at the top,
/// a glow of the theme color at the bottom, and a bright edge that turns towards the pointer.
struct GlassSurface<S: InsettableShape>: View {
    @ObservedObject private var theme = Theme.shared
    @Environment(\.paint) private var paint
    @Environment(\.colorScheme) private var scheme
    let shape: S
    var light: UnitPoint = .topLeading
    var strong = false

    var body: some View {
        ZStack {
            back
            shape.fill((paint ?? Ink.back).opacity(paint == nil ? dark : min(0.94, dark + 0.3)))
            shape.fill(LinearGradient(
                colors: [theme.hot.opacity(0), theme.hot.opacity(theme.glass.tint * 0.42)],
                startPoint: .init(x: 0.5, y: 0.35), endPoint: .bottom))
            shape.fill(LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(scheme == .dark ? 0.17 : 0.5), location: 0),
                    .init(color: Color.white.opacity(0.05), location: 0.32),
                    .init(color: Color.white.opacity(0), location: 0.5),
                ], startPoint: .top, endPoint: .bottom))
            if theme.glass.rim { rim }
        }
        .allowsHitTesting(false)
    }

    private var dark: Double {
        let base: Double
        switch theme.glass.kind {
        case .clear: base = 0.16
        case .frosted: base = 0.38
        case .deep: base = 0.72
        }
        return min(0.92, base + (strong ? 0.18 : 0))
    }

    @ViewBuilder private var back: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            Color.clear.glassEffect(theme.glass.kind == .clear ? .clear : .regular, in: shape)
        } else {
            blur
        }
        #else
        blur
        #endif
    }

    private var blur: some View {
        BlurBack(material: theme.glass.kind == .clear ? .fullScreenUI : .hudWindow).clipShape(shape)
    }

    private var rim: some View {
        let far = UnitPoint(x: 1 - light.x, y: 1 - light.y)
        return ZStack {
            // The soft light inside the edge is what makes it look thick. Thin layers look like a blur and cost far less.
            ForEach(1..<6) { i in
                shape.strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(0.075), Color.white.opacity(0.006)], startPoint: light, endPoint: far),
                    lineWidth: CGFloat(i) * 1.5)
            }
            shape.strokeBorder(
                LinearGradient(
                    stops: [
                        .init(color: Color.white.opacity(0.78), location: 0),
                        .init(color: Color.white.opacity(0.16), location: 0.34),
                        .init(color: Color.white.opacity(0.06), location: 0.62),
                        .init(color: theme.hot.opacity(0.62), location: 1),
                    ], startPoint: light, endPoint: far),
                lineWidth: 1)
        }
    }
}

/// Puts content on glass and lets the light follow the pointer.
struct GlassBody<S: InsettableShape>: ViewModifier {
    @ObservedObject private var theme = Theme.shared
    @Environment(\.colorScheme) private var scheme
    @State private var light = UnitPoint(x: 0.25, y: 0)
    @State private var size = CGSize(width: 1, height: 1)
    let shape: S
    var strong: Bool
    var lift: CGFloat

    func body(content: Content) -> some View {
        content
            .background(GlassSurface(shape: shape, light: light, strong: strong))
            .background(GeometryReader { box in
                Color.clear
                    .onAppear { size = box.size }
                    .onChange(of: box.size) { new in size = new }
            })
            .compositingGroup()
            .shadow(color: Color.black.opacity(lift > 0 ? (scheme == .dark ? 0.42 : 0.2) : 0), radius: lift, y: lift * 0.4)
            .onContinuousHover { phase in
                guard theme.glass.liveLight else { return }
                switch phase {
                case .active(let p):
                    // In sixteenths: you do not see the difference, and most moves draw nothing at all.
                    func step(_ v: CGFloat) -> CGFloat { (min(1, max(0, v)) * 16).rounded() / 16 }
                    let new = UnitPoint(x: step(p.x / max(1, size.width)), y: step(p.y / max(1, size.height)))
                    if new != light { light = new }
                case .ended:
                    withAnimation(theme.spring) { light = UnitPoint(x: 0.25, y: 0) }
                }
            }
    }
}

/// A card inside one of Gimbal's own windows. It looks like glass, but behind it there are only soft dots, so there is nothing to blur.
/// Flat colors and one gradient are drawn by the graphics chip. The real glass, for every card, made the window slow.
struct CardBody<S: InsettableShape>: ViewModifier {
    @ObservedObject private var theme = Theme.shared
    @Environment(\.paint) private var paint
    @Environment(\.colorScheme) private var scheme
    let shape: S
    var strong: Bool
    var lift: CGFloat

    private var back: Color {
        let base: Double
        switch theme.glass.kind {
        case .clear: base = 0.56
        case .frosted: base = 0.68
        case .deep: base = 0.84
        }
        return (paint ?? Ink.back).opacity(min(0.94, base + (strong ? 0.1 : 0)))
    }

    func body(content: Content) -> some View {
        let up = lift > 8
        content.background {
            ZStack {
                if up { shape.fill(paint ?? Ink.back).shadow(color: .black.opacity(scheme == .dark ? 0.42 : 0.2), radius: lift, y: lift * 0.4) }
                shape.fill(back)
                LinearGradient(stops: [
                    .init(color: .white.opacity(scheme == .dark ? 0.13 : 0.45), location: 0), .init(color: .white.opacity(0.03), location: 0.35),
                    .init(color: theme.hot.opacity(0.02), location: 0.5), .init(color: theme.hot.opacity(theme.glass.tint * 0.42), location: 1),
                ], startPoint: .top, endPoint: .bottom).clipShape(shape)
                if theme.glass.rim { shape.strokeBorder(Color.white.opacity(up ? 0.5 : strong ? 0.32 : 0.22), lineWidth: 1) }
            }
            .allowsHitTesting(false)
        }
    }
}

extension View {
    @ViewBuilder func glass<S: InsettableShape>(_ shape: S, strong: Bool = false, lift: CGFloat = 0, inside: Bool = false) -> some View {
        if inside { modifier(CardBody(shape: shape, strong: strong, lift: lift)) } else { modifier(GlassBody(shape: shape, strong: strong, lift: lift)) }
    }

    func glass(round: CGFloat, strong: Bool = false, lift: CGFloat = 0, inside: Bool = false) -> some View {
        glass(RoundedRectangle(cornerRadius: round * Theme.shared.glass.round, style: .continuous),
              strong: strong, lift: lift, inside: inside)
    }

    /// Small print in Gimbal's own colors.
    func quiet(_ size: CGFloat = 11) -> some View {
        font(.system(size: size, weight: .medium)).foregroundColor(Ink.muted)
    }

    func loud(_ size: CGFloat = 13, _ weight: Font.Weight = .semibold) -> some View {
        font(.system(size: size, weight: weight)).foregroundColor(Ink.sand)
    }
}

/// A drop of glass you can press. It gives a little, like something soft.
struct DropButton: ButtonStyle {
    @ObservedObject private var theme = Theme.shared
    var size: CGFloat = 30
    var on = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundColor(on ? Ink.back : Ink.sand)
            .frame(minWidth: size, minHeight: size)
            .background(Capsule(style: .circular).fill(on ? theme.hot : Ink.veil.opacity(configuration.isPressed ? 0.22 : 0.1)))
            .overlay(Capsule(style: .circular).strokeBorder(LinearGradient(
                colors: [Ink.veil.opacity(0.4), Ink.veil.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8))
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(theme.bouncy, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { down in if down { Haptic.tap() } }
            .contentShape(Capsule(style: .circular))
    }
}

struct PillButton: ButtonStyle {
    @ObservedObject private var theme = Theme.shared
    var on = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(on ? Ink.back : Ink.sand)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Capsule(style: .circular).fill(on ? theme.hot : Ink.veil.opacity(configuration.isPressed ? 0.22 : 0.1)))
            .overlay(Capsule(style: .circular).strokeBorder(Ink.veil.opacity(0.14), lineWidth: 0.8))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(theme.bouncy, value: configuration.isPressed)
            .animation(theme.spring, value: on)
            .onChange(of: configuration.isPressed) { down in if down { Haptic.tap() } }
            .contentShape(Capsule(style: .circular))
    }
}

// MARK: - Dots

/// A ring of dots that fills up, Gimbal's own meter.
struct DotRing: View {
    @ObservedObject private var theme = Theme.shared
    let value: Double
    var count = 28
    var dot: CGFloat = 3.4

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2 - dot
            let lit = min(1, max(0, value)) * Double(count)
            for i in 0..<count {
                let angle = Double(i) / Double(count) * 2 * Double.pi - Double.pi / 2
                let glow = min(1, max(0, lit - Double(i)))
                let d = dot * CGFloat(0.62 + 0.38 * glow)
                let x = size.width / 2 + CGFloat(cos(angle)) * radius
                let y = size.height / 2 + CGFloat(sin(angle)) * radius
                let spot = Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
                context.fill(spot, with: .color(glow > 0 ? theme.hot.opacity(0.35 + 0.65 * glow) : Ink.veil.opacity(0.16)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A row of dots that fills up.
struct DotBar: View {
    @ObservedObject private var theme = Theme.shared
    let value: Double
    var count = 24

    var body: some View {
        Canvas { context, size in
            let gap = size.width / CGFloat(count)
            let d = min(gap * 0.68, size.height)
            let lit = min(1, max(0, value)) * Double(count)
            for i in 0..<count {
                let glow = min(1, max(0, lit - Double(i)))
                let x = (CGFloat(i) + 0.5) * gap
                let spot = Path(ellipseIn: CGRect(x: x - d / 2, y: size.height / 2 - d / 2, width: d, height: d))
                context.fill(spot, with: .color(glow > 0 ? theme.hot.opacity(0.35 + 0.65 * glow) : Ink.veil.opacity(0.16)))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// The last minute as columns of dots.
struct DotGraph: View {
    @ObservedObject private var theme = Theme.shared
    let values: [Double]
    var top: Double = 1
    var rows = 6

    var body: some View {
        Canvas { context, size in
            let gap = size.height / CGFloat(rows)
            let columns = max(1, Int(size.width / gap))
            let d = gap * 0.62
            let shown = Array(values.suffix(columns))
            let start = columns - shown.count
            for c in 0..<columns {
                let value = c >= start ? shown[c - start] : 0
                let lit = Int((min(1, max(0, value / max(top, 0.0001))) * Double(rows)).rounded(.up))
                for r in 0..<rows {
                    let on = r < lit
                    if !on && r > 0 { continue }
                    let x = (CGFloat(c) + 0.5) * gap
                    let y = size.height - (CGFloat(r) + 0.5) * gap
                    let spot = Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
                    let shade = 0.45 + 0.55 * Double(r + 1) / Double(rows)
                    context.fill(spot, with: .color(on ? theme.hot.opacity(shade) : Ink.veil.opacity(0.14)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Figures made of dots, like an old departure board.
struct DotText: View {
    @ObservedObject private var theme = Theme.shared
    let text: String
    var color: Color?

    private static let shapes: [Character: [UInt8]] = [
        "0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31],
        "3": [31, 2, 4, 2, 1, 17, 14], "4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 30, 1, 1, 17, 14],
        "6": [6, 8, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14],
        "9": [14, 17, 17, 15, 1, 2, 12], ":": [0, 1, 1, 0, 1, 1, 0], ".": [0, 0, 0, 0, 0, 1, 1],
        "-": [0, 0, 0, 31, 0, 0, 0], "%": [24, 25, 2, 4, 8, 19, 3], " ": [0, 0, 0, 0, 0, 0, 0],
        "A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14],
        "D": [28, 18, 17, 17, 17, 18, 28], "E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
        "#": [10, 10, 31, 10, 31, 10, 10],
    ]

    private static func wide(_ c: Character) -> Int { c == ":" || c == "." ? 1 : (c == " " ? 2 : 5) }

    static func columns(_ text: String) -> Int {
        max(1, text.reduce(0) { $0 + wide($1) + 1 } - 1)
    }

    var body: some View {
        Canvas { context, size in
            let columns = DotText.columns(text)
            let gap = min(size.width / CGFloat(columns), size.height / 7)
            let d = gap * 0.78
            let left = (size.width - gap * CGFloat(columns)) / 2, up = (size.height - gap * 7) / 2
            var at = 0
            for c in text {
                let wide = DotText.wide(c)
                let rows = DotText.shapes[c] ?? DotText.shapes["-"]!
                for r in 0..<7 {
                    for k in 0..<wide {
                        let on = rows[r] & (1 << UInt8(wide - 1 - k)) != 0
                        let x = left + (CGFloat(at + k) + 0.5) * gap, y = up + (CGFloat(r) + 0.5) * gap
                        let spot = Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
                        if on {
                            context.fill(spot, with: .color(color ?? Ink.sand))
                        } else if theme.glass.dots {
                            context.fill(spot, with: .color(Ink.veil.opacity(0.07)))
                        }
                    }
                }
                at += wide + 1
            }
        }
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

// MARK: - Windows made of glass

/// A window without a frame. The glass itself is drawn by SwiftUI.
final class GlassPanel: NSPanel {
    var takesKeys = false
    var onEscape: (() -> Void)?
    /// Decides if it is light, dark or a color.
    let place: SkinPlace
    private static let all = NSHashTable<GlassPanel>.weakObjects()

    static func dress() { all.allObjects.forEach { $0.appearance = Theme.shared.skin($0.place).appearance } }

    /// The trial during a build really switches the apps on, without showing them to whoever is using the Mac.
    static var ghost = false
    override var alphaValue: CGFloat {
        get { GlassPanel.ghost ? super.alphaValue / 0.004 : super.alphaValue }
        set { super.alphaValue = GlassPanel.ghost ? newValue * 0.004 : newValue }
    }

    override var canBecomeKey: Bool { takesKeys }
    override var canBecomeMain: Bool { false }

    init(level: NSWindow.Level, takesKeys: Bool = false, place: SkinPlace) {
        self.place = place
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        self.takesKeys = takesKeys
        self.level = level
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
        appearance = Theme.shared.skin(place).appearance
        GlassPanel.all.add(self)
        if GlassPanel.ghost { alphaValue = 1 }
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    }

    override func cancelOperation(_ sender: Any?) { onEscape?() }

    /// Fades away and lets go of what it showed, so its measurements stop.
    func leave(soft: Bool = true) {
        guard soft, Theme.shared.motion, isVisible else {
            orderOut(nil)
            contentView = nil
            return
        }
        ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup({ step in
            step.duration = 0.13
            animator().alphaValue = 0
        }, completionHandler: { [self] in
            orderOut(nil)
            contentView = nil
        })
    }

    func show<V: View>(_ view: V) {
        let host = FirstClickHost(rootView: AnyView(Skinned(place: place) { view }))
        host.sizingOptions = []
        contentView = host
    }
}

/// Lets the first click on a window of an app in the background count.
final class FirstClickHost: NSHostingView<AnyView> {
    required init(rootView: AnyView) { super.init(rootView: rootView) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
