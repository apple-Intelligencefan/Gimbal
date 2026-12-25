import AppKit
import SwiftUI

struct ColorsRoot: View {
    @EnvironmentObject var model: ColorsModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        ZStack {
            switch model.stage {
            case .starting: Color.white
            case .denied: Trouble(symbol: "camera.fill", title: "The Camera Is Off For Gimbal", line: "Switch on Gimbal Colors under Privacy & Security, Camera. Then scan again.", settings: true)
            case .missing: Trouble(symbol: "video.slash.fill", title: "No Camera", line: "This Mac has no camera that Gimbal can use, or its lid is closed. You can still open your color history in Gimbal.", settings: false)
            case .hello: HelloView()
            case .aiming: AimView()
            case .pouring:
                Color.white
                if theme.motion { PourView(tint: model.tint, kind: model.pour, from: model.pouredAt, crown: model.crown) } else { model.tint.color.transition(.opacity) }
            case .result: ResultView()
            }
            if let rest = model.crown.rest, ![.denied, .missing, .hello].contains(model.stage) {
                CrownPill(rest: rest)
            } else if let text = model.message {
                note(text)
            }
        }
        .ignoresSafeArea()
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
            .padding(.horizontal, 20).padding(.vertical, 11)
            .background(Capsule(style: .circular).fill(Color.black.opacity(0.72)))
            .frame(maxHeight: .infinity, alignment: .top).padding(.top, 74)
            .transition(.move(edge: .top).combined(with: .opacity))
            .allowsHitTesting(false)
    }
}

/// Dark or light letters, whatever can be read on the color under it.
struct InkButton: ButtonStyle {
    let ink: Color
    var strong = false
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold)).foregroundColor(ink)
            .padding(.horizontal, 17).frame(height: 40)
            .background(Capsule(style: .circular).fill(ink.opacity(over ? 0.24 : (strong ? 0.18 : 0.1))))
            .overlay(Capsule(style: .circular).strokeBorder(ink.opacity(strong ? 0.5 : 0.22), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(Theme.shared.bouncy, value: configuration.isPressed)
            .animation(Theme.shared.quick, value: over)
            .onChange(of: configuration.isPressed) { down in if down { Haptic.tap() } }
            .contentShape(Capsule(style: .circular))
            .onHover { over = $0 }
    }
}

// MARK: - Looking

/// Gimbal's own red. These screens are white for the light, and a pale theme color would be gone on them.
private let onWhite = Color(.sRGB, red: 0.88, green: 0.27, blue: 0.17, opacity: 1)

/// Tells once what this Mac measures with, and how to hold things for that.
struct HelloView: View {
    @EnvironmentObject var model: ColorsModel
    @ObservedObject private var theme = Theme.shared
    private let ink = Color(.sRGB, red: 0.16, green: 0.11, blue: 0.09, opacity: 1)

    private var steps: [(symbol: String, title: String, line: String)] {
        model.gauge == .sensor
            ? [("sensor.fill", "Close, Not Against It", "Hold it in front of the camera, two or three fingers away. Flat against the screen there is no light on it."),
               ("doc.fill", "White Paper, Once", "The first time you hold up a white sheet. Your Mac learns its own light, and remembers it."),
               ("moon.fill", "Dark For A Moment", "The screen goes dark for two seconds. The difference is your color, whatever lamp is on in the room.")]
            : [("doc.fill", "On White Paper", "Lay the thing on a normal white sheet, and hold both in front of the camera."),
               ("viewfinder", "White All Around", "The thing fills the ring, and the camera sees white on every side of it."),
               ("hand.raised.fill", "Hold It Still", "One second is enough. The color is measured against the white, so the light in your room hardly matters.")]
    }

    var body: some View {
        ZStack {
            Color.white
            VStack(spacing: 0) {
                Image(systemName: model.gauge == .sensor ? "sensor.tag.radiowaves.forward.fill" : "camera.fill").font(.system(size: 44, weight: .semibold)).foregroundColor(onWhite).arrive(0, rise: -20)
                Text(model.gauge == .sensor ? "Your Mac Has A Color Sensor" : "This Mac Measures With The Camera").font(.system(size: 36, weight: .bold)).foregroundColor(ink).padding(.top, 20).arrive(1)
                Text(model.gauge == .sensor ? "It sits next to the camera and measures the light itself, so the color is far more exact. The camera stays off." : "It has no color sensor that Gimbal can read. With white paper in the picture, the camera gets close to the real color too.")
                    .font(.system(size: 16)).foregroundColor(ink.opacity(0.68)).multilineTextAlignment(.center).frame(maxWidth: 620).padding(.top, 10).arrive(2)
                HStack(alignment: .top, spacing: 18) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: step.symbol).font(.system(size: 22, weight: .semibold)).foregroundColor(onWhite).frame(height: 28)
                            Text(step.title).font(.system(size: 16, weight: .bold)).foregroundColor(ink)
                            Text(step.line).font(.system(size: 13)).foregroundColor(ink.opacity(0.68)).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(18).frame(width: 250, height: 170, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(ink.opacity(0.055)))
                        .arrive(3 + i)
                    }
                }
                .padding(.top, 36)
                HStack(spacing: 10) {
                    Button("Got It") { model.gotIt() }.buttonStyle(InkButton(ink: ink, strong: true))
                    Button("Close") { model.onClose?() }.buttonStyle(InkButton(ink: ink))
                }
                .padding(.top, 34).arrive(6)
            }
        }
    }
}

/// A white screen, because that is the lamp. The ring sits as close to the camera as it can, and shows what it sees.
struct AimView: View {
    @EnvironmentObject var model: ColorsModel
    @ObservedObject private var theme = Theme.shared
    private let ink = Color(.sRGB, red: 0.16, green: 0.11, blue: 0.09, opacity: 1)

    private var progress: Double {
        if case .holding(let p) = model.moment { return p }
        return 0
    }

    private var bySensor: Bool { model.gauge == .sensor }
    /// The sensor measures now, and every bit of light from the screen counts.
    private var dark: Bool { model.lamp != .white }

    /// Plain colors, because the answer is told in those.
    private var lamp: Color {
        switch model.lamp {
        case .white: return .white
        case .black: return Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 1)
        case .red: return Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 1)
        case .green: return Color(.sRGB, red: 0, green: 1, blue: 0, opacity: 1)
        case .blue: return Color(.sRGB, red: 0, green: 0, blue: 1, opacity: 1)
        }
    }

    private var title: String {
        switch model.moment {
        case .room: return "One Moment"
        case .takeAway: return "Take It Away For A Moment"
        case .tooClose: return "A Little Further Away"
        case .tooFar: return "Hold It Closer"
        case .noPaper: return "Put White Paper Behind It"
        case .glare: return "Too Much Light On The Paper"
        case .holding: return "Hold It Still"
        case .waiting:
            if model.learning { return "Hold Up White Paper First" }
            if !model.tries.isEmpty { return "And Once More" }
            return bySensor ? "Hold A Color Up Here" : "Hold It Up On White Paper"
        }
    }

    private var line: String {
        switch model.moment {
        case .room: return "Keep the space in front of the camera free."
        case .takeAway: return model.tries.isEmpty ? "The next scan starts when it is gone." : "Scan \(model.tries.count + 1) starts when it is gone."
        case .tooClose: return bySensor ? "Against the screen it is dark. Two or three fingers away works best." : "Against the lens it is dark."
        case .tooFar: return "The light in your room gets in beside it, so the color would be wrong. Two fingers from the screen, flat, and right over the sensor next to the camera."
        case .noPaper: return "The camera measures the color against the white around it. A normal sheet of paper is perfect."
        case .glare: return "Tilt it a little, or hold it further away."
        case .holding where model.learning: return "The screen goes dark and then slowly red, green and blue. This is only once."
        case .holding where bySensor: return "The screen goes dark for a moment."
        case .waiting where model.learning: return "\(spot), two or three fingers away. Your Mac learns its own light from it, and remembers that."
        default: return bySensor ? "\(spot), two or three fingers away. The sensor is right next to it, and the camera itself stays off." : "Lay the thing on a white sheet. \(spot), so that you see white all around it."
        }
    }

    /// Every Mac has its camera somewhere else.
    private var spot: String {
        switch model.crown {
        case .notch: return "In front of the notch, where the camera is"
        case .island: return "In front of the camera, just above the black island"
        case .webcam: return "In front of the camera, in the edge right above your screen"
        case .away(let name): return "In front of \(name)"
        }
    }

    /// How far the ring stays from the top. For the sensor it leaves the light close to the camera alone.
    private var room: CGFloat {
        switch model.crown {
        case .notch(_, let h), .island(_, let h): return CGFloat(h + Crown.hang) + (bySensor ? 190 : 28)
        case .webcam: return bySensor ? 230 : 72
        case .away: return 0
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            lamp
            // Waves are light too, so they wait while the sensor measures.
            if !bySensor || model.moment == .waiting { CrownWaves(crown: model.crown, color: bySensor ? ink.opacity(0.35) : model.live.color) }
            VStack(spacing: 0) {
                if model.crown.isAway { Spacer() }
                ZStack {
                    if bySensor {
                        Text(progress > 0 ? "\(Int(progress * 100))%" : "").font(.system(size: 40, weight: .bold).monospacedDigit()).foregroundColor(onWhite)
                    } else {
                        Circle().fill(model.live.color).frame(width: 178, height: 178)
                            .animation(theme.quick, value: model.live)
                    }
                    Canvas { context, size in
                        // One dot per picture it was still for.
                        for i in 0..<48 {
                            let a = Double(i) / 48 * 2 * .pi - .pi / 2, on = Double(i) / 48 < progress
                            let r = Double(size.width) / 2 - 8, d = on ? 10.0 : 5.0
                            let p = CGPoint(x: Double(size.width) / 2 + cos(a) * r, y: Double(size.height) / 2 + sin(a) * r)
                            context.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)),
                                         with: .color(on ? onWhite : ink.opacity(0.22)))
                        }
                    }
                    .frame(width: bySensor ? 170 : 232, height: bySensor ? 170 : 232)
                }
                .opacity(dark ? 0.3 : 1)
                .arrive(0, rise: -40, from: 0.8)
                .padding(.top, room)
                Text(title).font(.system(size: 34, weight: .bold)).foregroundColor(dark ? .white : ink).id(title).transition(.opacity.combined(with: .scale(scale: 0.94))).padding(.top, 26)
                    .animation(theme.spring, value: title).opacity(dark ? 0.35 : 1)
                Text(line).font(.system(size: 16)).foregroundColor(dark ? .white : ink.opacity(0.65)).multilineTextAlignment(.center).frame(maxWidth: 720).padding(.top, 8).opacity(dark ? 0.35 : 1)
                if model.settings.threeTimes && !dark {
                    HStack(spacing: 14) {
                        ForEach(0..<3, id: \.self) { i in
                            Circle().fill(i < model.tries.count ? model.tries[i].color : Color.clear)
                                .overlay(Circle().strokeBorder(ink.opacity(0.3), lineWidth: 1.5)).frame(width: 34, height: 34).pops(i < model.tries.count, 1.35)
                        }
                    }
                    .padding(.top, 24)
                }
                Spacer()
                if !dark {
                    if !model.book.entries.isEmpty { HistoryStrip(ink: ink).padding(.bottom, 24) }
                    HStack(spacing: 10) {
                        if bySensor && !model.learning {
                            Button("Learn White Paper Again") { model.learnAgain() }.buttonStyle(InkButton(ink: ink)).help("For when the colors look off. It takes ten seconds.")
                        }
                        if model.moment == .tooFar && !model.learning {
                            Button("Measure Anyway") { model.measureAnyway() }.buttonStyle(InkButton(ink: ink)).help("For something small. The color is only about right then.")
                        }
                        if model.needsPaper {
                            Button("Scan Without Paper") { model.withoutPaper() }.buttonStyle(InkButton(ink: ink)).help("Quicker, but the camera only guesses then.")
                        }
                        Button("Close") { model.onClose?() }.buttonStyle(InkButton(ink: ink))
                    }
                    .padding(.bottom, 34)
                }
            }
        }
    }
}

struct HistoryStrip: View {
    @EnvironmentObject var model: ColorsModel
    let ink: Color

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(model.book.entries.prefix(12).enumerated()), id: \.element.id) { i, old in
                Button { model.show(old) } label: {
                    VStack(spacing: 6) {
                        Circle().fill(old.tint.color).overlay(Circle().strokeBorder(ink.opacity(0.35), lineWidth: 1.5)).frame(width: 44, height: 44)
                        Text(old.hex).font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundColor(ink.opacity(0.8))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).lifts(1.12).arrive(i, rise: 14).help(old.tint.name).accessibilityLabel("\(old.tint.name), \(old.hex)")
                .contextMenu {
                    Button("Scan It Again") { model.aim(instead: old.id) }
                    Button("Copy Code") { model.put("#" + old.hex) }
                    Button("Remove") { model.forget(old) }
                }
            }
        }
    }
}

// MARK: - The result

struct ResultView: View {
    @EnvironmentObject var model: ColorsModel
    @State private var history = false

    private var ink: Color { model.tint.wantsWhite ? .white : Color(.sRGB, red: 0.08, green: 0.06, blue: 0.05, opacity: 1) }

    var body: some View {
        ZStack {
            // Exactly the color of the code, without any shine on it.
            model.tint.color.onTapGesture { withAnimation(Theme.shared.quick) { model.bare.toggle() } }
            if !model.bare { content }
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Spacer()
            Text(model.exact ? model.tint.name : "Around \(model.tint.name)").font(.system(size: 22, weight: .semibold)).foregroundColor(ink.opacity(0.75)).arrive(1)
            DotText(text: "#" + model.tint.hex, color: ink).frame(width: 640, height: 118).arrive(0, rise: -30, from: 0.9).padding(.top, 20)
                .accessibilityLabel("#" + model.tint.hex)
            HStack(spacing: 10) {
                ForEach(["#" + model.tint.hex, model.tint.rgb, model.tint.hsl], id: \.self) { code in
                    Button { model.put(code) } label: { Label(code, systemImage: "doc.on.doc") }.buttonStyle(InkButton(ink: ink)).help("Copy")
                }
            }
            .arrive(3).padding(.top, 30)
            if !model.exact {
                Text(model.gauge == .sensor ? "The light in your room got in beside it, so this is only about right. Hold it closer for the real color." : "Without white paper the camera only guesses. Scan it again on a white sheet for the real color.").font(.system(size: 14)).foregroundColor(ink.opacity(0.75)).padding(.top, 16)
            }
            if model.apart > 12 {
                Text("The three scans differ a lot. Hold it a little closer, or scan again.").font(.system(size: 14)).foregroundColor(ink.opacity(0.75)).padding(.top, 16)
            }
            if model.tuning { sliders.padding(.top, 26) }
            Spacer()
            if history { HistoryStrip(ink: ink).padding(.bottom, 20) }
            HStack(spacing: 10) {
                Button { model.scanAgain() } label: { Label("Not Right, Scan Again", systemImage: "arrow.counterclockwise") }.buttonStyle(InkButton(ink: ink, strong: true))
                Button { model.scanNew() } label: { Label("New Color", systemImage: "plus") }.buttonStyle(InkButton(ink: ink))
                Button { withAnimation(Theme.shared.spring) { model.openTuning() } } label: { Label(model.tuning ? "Keep" : "Fine Tune", systemImage: "slider.horizontal.3") }
                    .buttonStyle(InkButton(ink: ink, strong: model.tuning))
                Button { withAnimation(Theme.shared.spring) { history.toggle() } } label: { Label("History", systemImage: "clock") }.buttonStyle(InkButton(ink: ink, strong: history))
            }
            HStack(spacing: 10) {
                Menu {
                    ForEach(ColorsModel.Paper.allCases) { paper in Button(paper.rawValue) { model.hang(paper) } }
                    if model.changedWallpaper {
                        Divider()
                        Button("Put My Old One Back") { model.putBack() }
                    }
                } label: { Label("Wallpaper", systemImage: "photo") }
                    .menuStyle(.button).menuIndicator(.hidden).buttonStyle(InkButton(ink: ink)).fixedSize()
                Button { model.saveSheet() } label: { Label("Save As A4", systemImage: "doc") }.buttonStyle(InkButton(ink: ink))
                ShareLink(item: model.link, subject: Text("#" + model.tint.hex), message: Text("\(model.tint.name), #\(model.tint.hex)")) { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(InkButton(ink: ink))
                Button { model.put(model.link.absoluteString) } label: { Label("Copy Link", systemImage: "link") }.buttonStyle(InkButton(ink: ink))
                Button { model.onClose?() } label: { Label("Close", systemImage: "xmark") }.buttonStyle(InkButton(ink: ink))
            }
            .padding(.top, 10)
            Text("Click the color, or press Space, to see nothing else.").font(.system(size: 12)).foregroundColor(ink.opacity(0.55)).padding(.top, 16).padding(.bottom, 26)
        }
    }

    private var sliders: some View {
        VStack(spacing: 10) {
            slider("Shade", model.shade.h) { model.tune(h: $0) }
            slider("Strength", model.shade.s) { model.tune(s: $0) }
            slider("Light", model.shade.v) { model.tune(v: $0) }
        }
        .padding(18).frame(width: 460)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(ink.opacity(0.1)))
    }

    private func slider(_ title: String, _ value: Double, _ change: @escaping (Double) -> Void) -> some View {
        HStack {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(ink).frame(width: 74, alignment: .leading)
            Slider(value: Binding(get: { value }, set: change), in: 0...1).tint(ink).accessibilityLabel(title)
        }
    }
}

struct Trouble: View {
    @EnvironmentObject var model: ColorsModel
    let symbol: String
    let title: String
    let line: String
    let settings: Bool

    var body: some View {
        ZStack {
            Ink.back
            VStack(spacing: 16) {
                Image(systemName: symbol).font(.system(size: 54, weight: .semibold)).foregroundColor(Theme.shared.hot)
                Text(title).font(.system(size: 30, weight: .bold)).foregroundColor(Ink.sand)
                Text(line).font(.system(size: 15)).foregroundColor(Ink.muted).multilineTextAlignment(.center).frame(maxWidth: 440)
                HStack(spacing: 10) {
                    if settings {
                        Button("Open Settings") {
                            if let page = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") { NSWorkspace.shared.open(page) }
                            model.onClose?()
                        }
                        .buttonStyle(InkButton(ink: Ink.sand, strong: true))
                    }
                    Button("Close") { model.onClose?() }.buttonStyle(InkButton(ink: Ink.sand))
                }
                .padding(.top, 8)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}
