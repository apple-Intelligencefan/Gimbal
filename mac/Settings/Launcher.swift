import AppKit
import SwiftUI

/// What the window shows: the launcher, the tab of one app, or something for all of them.
enum Place: Hashable {
    case apps, part(Part), guides(String?), look, players, news, feedback, test, about
}

/// The picture of an app inside Gimbal: a drop of glass in the color of your theme.
struct PartIcon: View {
    @EnvironmentObject var model: SettingsModel
    let part: Part
    var size: CGFloat = 54
    var lit = true

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(
                colors: lit ? [model.hot, model.warm.opacity(0.75)] : [Ink.veil.opacity(0.14), Ink.veil.opacity(0.05)],
                startPoint: .topLeading, endPoint: .bottomTrailing))
            // Soft at its edge by itself: a blur for every icon is slow while you scroll.
            Ellipse().fill(EllipticalGradient(stops: [.init(color: .white.opacity(lit ? 0.22 : 0.08), location: 0.8), .init(color: .white.opacity(0), location: 1)]))
                .frame(width: size * 1.22, height: size * 0.92).offset(x: -size * 0.15, y: -size * 0.45)
            Image(systemName: part.symbol).font(.system(size: size * 0.42, weight: .bold)).foregroundColor(lit ? Ink.back : Ink.sand)
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.strokeBorder(LinearGradient(
            colors: [Color.white.opacity(0.65), Color.white.opacity(0.05), Color.white.opacity(0.25)],
            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(0.8, size * 0.02)))
        .accessibilityHidden(true)
    }
}

/// The first page: every app of Gimbal as a card. Add one and it gets its own tab.
struct LauncherPage: View {
    @EnvironmentObject var model: SettingsModel
    @ObservedObject private var theme = Theme.shared
    private let columns = [GridItem(.adaptive(minimum: 236), spacing: 16)]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if model.unseen { NewsCard() } else if !model.guidesSeen.contains("start") { StartCard() }
            HStack(alignment: .top) {
                PageTitle(title: "Apps", line: "Add what you like. Every app gets its own tab, and uses nothing until you add it.")
                Spacer()
                let missing = Part.allCases.filter { !model.config.parts.added.contains($0) }
                if !missing.isEmpty {
                    Button("Add All") { missing.forEach { model.add($0, open: false) } }.buttonStyle(SoftButton(color: model.hot))
                }
            }
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(Array(Part.allCases.enumerated()), id: \.element) { i, part in LauncherCard(part: part).arrive(i) }
            }
        }
        .animation(theme.spring, value: model.config.parts.added)
    }
}

struct LauncherCard: View {
    @EnvironmentObject var model: SettingsModel
    @ObservedObject private var theme = Theme.shared
    @State private var over = false
    let part: Part

    private var added: Bool { model.config.parts.added.contains(part) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                PartIcon(part: part, lit: added).pops(added, 1.18).scaleEffect(over && theme.motion ? 1.06 : 1, anchor: .topLeading)
                Spacer()
                if added {
                    Toggle(part.title, isOn: model.isOn(part)).labelsHidden().toggleStyle(.switch).tint(model.hot)
                }
            }
            .ticks(model.config.isOn(part))
            VStack(alignment: .leading, spacing: 4) {
                Text(part.title).font(.system(size: 17, weight: .bold)).foregroundColor(Ink.sand)
                Text(part.line).font(.system(size: 12)).foregroundColor(Ink.muted)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true).frame(height: 46, alignment: .topLeading)
            }
            HStack {
                if added {
                    Button("Open") { model.place = .part(part) }.buttonStyle(SoftButton(color: model.hot))
                    Spacer()
                    Text(model.partState(part)).font(.system(size: 11, weight: .medium)).foregroundColor(Ink.muted)
                } else {
                    Button { model.add(part, open: true) } label: { Label("Add", systemImage: "plus") }
                        .buttonStyle(SoftButton(color: model.hot, strong: true))
                }
            }
        }
        .padding(18)
        .glass(round: 24, strong: over, lift: over ? 12 : 5, inside: true)
        .scaleEffect(over && theme.motion ? 1.015 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture { if added { model.place = .part(part) } }
        .onHover { now in withAnimation(theme.bouncy) { over = now } }
    }
}

/// The top of every app's tab, with its main switch.
struct PartHead: View {
    @EnvironmentObject var model: SettingsModel
    let part: Part

    var body: some View {
        HStack(spacing: 16) {
            PartIcon(part: part, size: 50, lit: model.config.isOn(part)).pops(model.config.isOn(part), 1.16).ticks(model.config.isOn(part))
            VStack(alignment: .leading, spacing: 3) {
                Text(part.title).font(.system(size: 24, weight: .bold)).foregroundColor(Ink.sand)
                Text(part.line).font(.system(size: 12.5)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Button { withAnimation(Theme.shared.spring) { model.showing = model.showing == part ? nil : part } } label: {
                HStack(spacing: 6) {
                    if !model.guidesSeen.contains(part.rawValue) { Circle().fill(model.hot).frame(width: 6, height: 6) }
                    Text(model.showing == part ? "Hide Tutorial" : "How It Works")
                }
            }
            .buttonStyle(SoftButton(color: model.hot)).fixedSize()
            Toggle(part.title, isOn: model.isOn(part)).labelsHidden().toggleStyle(.switch).tint(model.hot).controlSize(.large)
            Menu {
                Button("Remove \(part.title)") { model.remove(part) }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 16))
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 26)
            .help("Its settings are kept for when you add it again.")
        }
    }
}

struct RootView: View {
    @EnvironmentObject var model: SettingsModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        HStack(spacing: 0) {
            Sidebar().frame(width: 208)
            VStack(spacing: 0) {
                if needsPermission { PermissionBar() }
                ScrollView {
                    page.arrive(from: 1).padding(26).frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .id(model.place)
            }
        }
        .background {
            let look = model.config.look
            ZStack { BackdropView(kind: look.backdrop, moves: look.backdropMoves).id(look.backdrop).transition(.opacity) }
                .animation(theme.motion ? .easeInOut(duration: 0.6) : nil, value: look.backdrop)
                .ignoresSafeArea()
        }
        .overlay { if !model.config.welcomed { WelcomeView() } }
        .overlay(alignment: .bottom) { Toast() }
        .dressed(.settings)
        .tint(model.hot)
    }

    /// Only the trackpad, the windows and the notch's volume keys need it.
    private var needsPermission: Bool {
        !model.status.running || (!model.status.trusted && [Part.trackpad, .windows, .island, .clipboard].contains { model.config.isOn($0) })
    }

    @ViewBuilder private var page: some View {
        switch model.place {
        case .apps: LauncherPage()
        case .part(let part): PartPage(part: part)
        case .guides(let id): GuidesPage(id: id)
        case .look: LookPage()
        case .players: PlayersPage()
        case .news: NewsPage()
        case .feedback: FeedbackPage()
        case .test: TestPage()
        case .about: AboutPage()
        }
    }
}

struct PartPage: View {
    @EnvironmentObject var model: SettingsModel
    let part: Part

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PartHead(part: part)
            if model.showing == part, let guide = Guides.of(part.rawValue) {
                GuideCard(guide: guide) {
                    model.sawGuide(part.rawValue)
                    withAnimation(Theme.shared.spring) { model.showing = nil }
                }
                .transition(.opacity)
            }
            switch part {
            case .trackpad: TrackpadTabs()
            case .dock: DockPage()
            case .island: IslandPage()
            case .widgets: WidgetsPage()
            case .menuBar: MenuBarPage()
            case .windows: WindowsPage()
            case .clipboard: ClipboardPage()
            case .wallpapers: WallpapersPage()
            case .files: FilesPage()
            case .cargo: CargoPage()
            case .colors: ColorsPage()
            }
        }
    }
}

/// The pages of the trackpad, inside its own tab.
struct TrackpadTabs: View {
    @EnvironmentObject var model: SettingsModel
    @Namespace private var pill

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 2) {
                ForEach(Page.trackpad) { page in tab(page) }
            }
            .padding(4)
            .glass(Capsule(style: .circular), inside: true)
            .animation(Theme.shared.spring, value: model.page)
            .ticks(model.page)
            Group {
            switch model.page {
            case .shapes: ShapesPage()
            case .ready: ReadyPage()
            case .switches: SwitchesPage()
            case .key: KeyPage()
            case .look: DisplayPage()
            case .feel: FeelPage()
            case .quiet: QuietPage()
            default: PadPage()
            }
            }
            .id(model.page).arrive(0, rise: 10)
        }
    }

    private func tab(_ page: Page) -> some View {
        let chosen = model.page == page
        return Button { model.page = page } label: {
            Text(page.rawValue).font(.system(size: 12, weight: .semibold)).fixedSize()
                .foregroundColor(chosen ? Ink.back : Ink.muted)
                .padding(.horizontal, 11).frame(height: 27)
                .background { if chosen { Capsule(style: .circular).fill(model.hot).matchedGeometryEffect(id: "tab", in: pill) } }
                .contentShape(Capsule(style: .circular))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

struct Sidebar: View {
    @EnvironmentObject var model: SettingsModel
    @ObservedObject private var theme = Theme.shared
    @Namespace private var pill
    @State private var over: Place?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 9) {
                LogoMark().frame(width: 26, height: 26)
                Text("Gimbal").font(.system(size: 20, weight: .heavy)).foregroundColor(Ink.sand)
            }
            .padding(.leading, 8).padding(.top, 34).padding(.bottom, 14)
            ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 3) {
            row(.apps, "Apps", "square.grid.2x2.fill")
            if !model.config.parts.added.isEmpty {
                Text("Your Apps").font(.system(size: 11, weight: .bold)).foregroundColor(Ink.muted).padding(.leading, 10).padding(.top, 14)
                    .padding(.bottom, 2)
            }
            ForEach(model.config.parts.added) { part in
                row(.part(part), part.title, part.symbol, on: model.config.isOn(part))
                    .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .opacity))
            }
            }
            }
            Divider().padding(.vertical, 5)
            row(.guides(nil), "Tutorials", "graduationcap.fill")
            row(.look, "Look", "paintpalette.fill")
            row(.players, "Music App", "music.note")
            row(.news, "What's New", "sparkles", on: model.unseen ? true : nil)
            row(.feedback, "Feedback", "bubble.left.fill")
            row(.test, "Test Mode", "checklist")
            row(.about, "About", "info.circle.fill")
        }
        .padding(10)
        .frame(maxHeight: .infinity)
        .glass(round: 22, inside: true)
        .padding(10)
        .animation(theme.spring, value: model.config.parts.added)
        .animation(theme.spring, value: model.place)
        .ticks(model.place)
    }

    private func isOpen(_ place: Place) -> Bool {
        if case .guides = place, case .guides = model.place { return true }
        return model.place == place
    }

    private func row(_ place: Place, _ title: String, _ symbol: String, on: Bool? = nil) -> some View {
        let chosen = isOpen(place)
        return Button { model.place = place } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 20).foregroundColor(chosen ? Ink.back : model.hot).pops(chosen, 1.2)
                Text(title).foregroundColor(chosen ? Ink.back : Ink.sand).lineLimit(1).fixedSize()
                    .offset(x: over == place && !chosen && theme.motion ? 3 : 0)
                Spacer(minLength: 0)
                if let on = on {
                    Circle().fill(on ? (chosen ? Ink.back : model.hot) : Color.clear).frame(width: 6, height: 6)
                        .overlay(Circle().strokeBorder(chosen ? Ink.back : Ink.muted, lineWidth: on ? 0 : 1))
                        .accessibilityLabel(on ? "On" : "Off")
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 10).frame(height: 32)
            .background {
                let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
                if chosen { shape.fill(model.hot).matchedGeometryEffect(id: "row", in: pill) } else { shape.fill(Ink.veil.opacity(over == place ? 0.08 : 0)) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { on in withAnimation(theme.spring) { if on { over = place } else if over == place { over = nil } } }
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
