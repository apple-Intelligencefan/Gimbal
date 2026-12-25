import AppKit
import SwiftUI

/// The moving picture of one step. It only moves while you can see it.
struct GuideStage: View {
    @EnvironmentObject var model: SettingsModel
    @ObservedObject private var theme = Theme.shared
    let step: Guide.Step
    @State private var start = Date()
    @State private var shown = true

    /// The last moment stays a little longer before it begins again.
    private let rest = 1.0

    var body: some View {
        let moves = theme.motion && shown
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moves)) { time in
            let passed = time.date.timeIntervalSince(start).truncatingRemainder(dividingBy: step.s + rest)
            let moment = theme.motion ? min(1, max(0, passed / step.s)) : step.still
            Canvas { context, size in
                GuidePainter(hot: theme.hot, warm: theme.warm, words: { Guides.words($0, model.config) }).draw(step.scene, at: moment, in: context, size: size)
            }
        }
        .aspectRatio(Guides.field.width / Guides.field.height, contentMode: .fit)
        .background(GuidePainter.fixed("ink"))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Guides.words(step.line, model.config))
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { note in
            guard let window = note.object as? NSWindow, window.isMainWindow || !shown else { return }
            shown = window.occlusionState.contains(.visible)
        }
    }
}

struct GuidePainter {
    let hot: Color
    let warm: Color
    let words: (String) -> String

    private static let colors: [String: UInt32] = [
        "sand": 0xF3E9E1, "muted": 0xA08F85, "ink": 0x0E0B0A, "panel": 0x181211, "raised": 0x2A201C, "line": 0x4A3A34,
        "white": 0xFFFFFF, "black": 0x000000, "green": 0x2C8C6A, "blue": 0x3A62C9, "yellow": 0xF2B632,
    ]

    static func fixed(_ name: String) -> Color {
        let v = colors[name] ?? UInt32(name, radix: 16) ?? 0
        return Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }

    private func color(_ paint: Piece.Paint) -> Color {
        let base = paint.name == "hot" ? hot : paint.name == "warm" ? warm : GuidePainter.fixed(paint.name)
        return base.opacity(paint.strength)
    }

    func draw(_ scene: [Piece], at t: Double, in whole: GraphicsContext, size: CGSize) {
        let k = size.width / Guides.field.width
        for one in scene {
            let seen = one.o?.value(t) ?? 1
            if seen <= 0.01 { continue }
            var context = whole
            context.opacity = seen
            let x = (one.x?.value(t) ?? 0) * k, y = (one.y?.value(t) ?? 0) * k
            switch one.k {
            case "b": box(one, CGRect(x: x, y: y, width: (one.w?.value(t) ?? 0) * k, height: (one.h?.value(t) ?? 0) * k), k, context)
            case "t":
                guard let text = one.t else { continue }
                let letters = Text(words(text)).font(.system(size: (one.z ?? 11) * k, weight: .semibold)).foregroundColor(one.f.map(color) ?? .white)
                context.draw(letters, at: CGPoint(x: x, y: y), anchor: one.a == "l" ? .leading : .center)
            default: line(one, x, y, one.p?.value(t) ?? 1, k, context)
            }
        }
    }

    private func box(_ one: Piece, _ rect: CGRect, _ k: CGFloat, _ context: GraphicsContext) {
        guard rect.width > 0.5, rect.height > 0.5 else { return }
        let path = Path(roundedRect: rect, cornerRadius: min((one.r ?? 0) * k, rect.width / 2, rect.height / 2), style: .continuous)
        if let fill = one.f {
            if fill.name == "wall" {
                let ends = [warm, hot].map { side in Color(nsColor: NSColor(side).blended(withFraction: side == warm ? 0.45 : 0.62, of: NSColor(GuidePainter.fixed("ink"))) ?? .black) }
                context.fill(path, with: .linearGradient(Gradient(colors: ends), startPoint: rect.origin, endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
            } else {
                context.fill(path, with: .color(color(fill)))
            }
        }
        if let edge = one.s { context.stroke(path, with: .color(color(edge)), lineWidth: (one.sw ?? 1) * k) }
    }

    private func line(_ one: Piece, _ x: CGFloat, _ y: CGFloat, _ part: Double, _ k: CGFloat, _ context: GraphicsContext) {
        guard let d = one.d, d.count > 3 else { return }
        var path = Path()
        for i in stride(from: 0, to: d.count - 1, by: 2) {
            let point = CGPoint(x: d[i] * k + x, y: d[i + 1] * k + y)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        if one.c == 1 { path.closeSubpath() }
        if let fill = one.f { context.fill(path, with: .color(color(fill))) }
        if let edge = one.s, part > 0 {
            context.stroke(part < 1 ? path.trimmedPath(from: 0, to: part) : path, with: .color(color(edge)),
                           style: StrokeStyle(lineWidth: (one.w?.value(0) ?? 1) * k, lineCap: .round, lineJoin: .round))
        }
    }
}

/// A whole guide: the picture beside its steps, with tips and answers below.
struct GuideCard: View {
    @EnvironmentObject var model: SettingsModel
    @ObservedObject private var theme = Theme.shared
    let guide: Guide
    /// Everything at once on the Tutorials page. In a tab the tips wait behind a button.
    var whole = false
    var done: () -> Void
    @State private var at = 0
    @State private var more = false

    var body: some View {
        Plate(padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(guide.title).font(.system(size: 16, weight: .bold)).foregroundColor(Ink.sand)
                    Text("\(at + 1) of \(guide.steps.count)").font(.system(size: 11.5, weight: .medium)).foregroundColor(Ink.muted).monospacedDigit()
                    Spacer()
                    if !whole { Button("Got It", action: done).buttonStyle(SoftButton(color: model.hot)) }
                }
                HStack(alignment: .top, spacing: 18) {
                    GuideStage(step: guide.steps[at]).id(at).transition(.opacity.combined(with: .scale(scale: 0.97))).frame(minWidth: 300, maxWidth: 440)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(guide.steps.indices, id: \.self) { i in row(i) }
                        Spacer(minLength: 10)
                        HStack(spacing: 8) {
                            if at > 0 { Button("Back") { go(at - 1) }.buttonStyle(SoftButton(color: model.hot)) }
                            Button(at + 1 < guide.steps.count ? "Next" : "Done") { if at + 1 < guide.steps.count { go(at + 1) } else { done() } }
                                .buttonStyle(SoftButton(color: model.hot, strong: true))
                            Spacer(minLength: 0)
                            if !whole { Button(more ? "Fewer Tips" : "Tips And Help") { withAnimation(theme.spring) { more.toggle() } }.buttonStyle(SoftButton(color: model.hot)) }
                        }
                    }
                    .frame(minWidth: 250, maxWidth: .infinity, alignment: .leading)
                }
                if whole || more { extras }
            }
        }
    }

    private func go(_ i: Int) { withAnimation(theme.spring) { at = i } }

    private func row(_ i: Int) -> some View {
        let now = i == at
        return Button {
            Haptic.tap()
            go(i)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text("\(i + 1)").font(.system(size: 11, weight: .bold)).foregroundColor(now ? Ink.back : Ink.sand).frame(width: 20, height: 20)
                    .background(Circle().fill(now ? model.hot : i < at ? model.hot.opacity(0.3) : Ink.veil.opacity(0.1))).pops(now, 1.2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(guide.steps[i].title).font(.system(size: 13, weight: .semibold)).foregroundColor(now ? Ink.sand : Ink.muted).padding(.top, 2)
                    if now {
                        Text(Guides.words(guide.steps[i].line, model.config)).font(.system(size: 12.5)).foregroundColor(Ink.sand.opacity(0.86))
                            .fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(now ? .isSelected : [])
    }

    private var extras: some View {
        HStack(alignment: .top, spacing: 26) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Good To Know").font(.system(size: 13, weight: .bold)).foregroundColor(model.hot)
                ForEach(guide.tips.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Circle().fill(model.hot).frame(width: 5, height: 5).offset(y: -2)
                        Text(Guides.words(guide.tips[i].line, model.config)).font(.system(size: 12.5)).foregroundColor(Ink.sand).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 10) {
                Text("If It Does Not Work").font(.system(size: 13, weight: .bold)).foregroundColor(model.hot)
                ForEach(guide.help.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(guide.help[i].ask).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Ink.sand).fixedSize(horizontal: false, vertical: true)
                        Text(Guides.words(guide.help[i].line, model.config)).font(.system(size: 12.5)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(.top, 4)
    }
}

/// Every guide in one place, also of apps that you did not add yet.
struct GuidesPage: View {
    @EnvironmentObject var model: SettingsModel
    let id: String?
    private let columns = [GridItem(.adaptive(minimum: 236), spacing: 14)]

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            if let guide = id.flatMap(Guides.of) {
                HStack(spacing: 12) {
                    Button { model.place = .guides(nil) } label: { Label("All Tutorials", systemImage: "chevron.left") }.buttonStyle(SoftButton(color: model.hot))
                    Spacer()
                    if let part = Part(rawValue: guide.id) {
                        let added = model.config.parts.added.contains(part)
                        Button(added ? "Open \(part.title)" : "Add \(part.title)") {
                            if added { model.place = .part(part) } else { model.add(part, open: true) }
                        }
                        .buttonStyle(SoftButton(color: model.hot, strong: !added))
                    }
                }
                PageTitle(title: name(guide), line: guide.line)
                GuideCard(guide: guide, whole: true) {
                    model.sawGuide(guide.id)
                    model.place = .guides(nil)
                }
            } else {
                PageTitle(title: "Tutorials", line: "See how everything works, one step at a time.")
                LazyVGrid(columns: columns, spacing: 14) { ForEach(Array(Guides.all.enumerated()), id: \.element.id) { i, guide in card(guide).lifts(1.02).arrive(i) } }
            }
        }
    }

    private func name(_ guide: Guide) -> String { Part(rawValue: guide.id)?.title ?? guide.title }

    private func card(_ guide: Guide) -> some View {
        let seen = model.guidesSeen.contains(guide.id)
        return Button { model.place = .guides(guide.id) } label: {
            HStack(alignment: .top, spacing: 13) {
                if let part = Part(rawValue: guide.id) { PartIcon(part: part, size: 42) } else { LogoMark().frame(width: 42, height: 42) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(name(guide)).font(.system(size: 14.5, weight: .bold)).foregroundColor(Ink.sand)
                    Text(guide.line).font(.system(size: 12)).foregroundColor(Ink.muted).multilineTextAlignment(.leading).lineLimit(2, reservesSpace: true)
                    HStack(spacing: 5) {
                        if seen { Image(systemName: "checkmark.circle.fill").foregroundColor(model.hot) }
                        Text(seen ? "Seen" : "\(guide.steps.count) Steps").foregroundColor(Ink.muted)
                    }
                    .font(.system(size: 11, weight: .semibold)).padding(.top, 3)
                }
                Spacer(minLength: 0)
            }
            .padding(15).frame(maxWidth: .infinity, alignment: .topLeading)
            .glass(round: 20, inside: true)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// On the first page, for someone who is new here. One click puts it away for good.
struct StartCard: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        Plate {
            HStack(spacing: 14) {
                Image(systemName: "graduationcap.fill").font(.system(size: 20)).foregroundColor(model.hot)
                VStack(alignment: .leading, spacing: 2) {
                    Text("New Here?").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.sand)
                    Text("See in a minute how Gimbal works. Every app has its own tutorial too.").font(.system(size: 12.5)).foregroundColor(Ink.muted)
                }
                Spacer()
                Button("Not Now") { withAnimation(Theme.shared.spring) { model.sawGuide("start") } }.buttonStyle(SoftButton(color: model.hot))
                Button("Show Me") { model.place = .guides("start") }.buttonStyle(SoftButton(color: model.hot, strong: true))
            }
        }
    }
}
