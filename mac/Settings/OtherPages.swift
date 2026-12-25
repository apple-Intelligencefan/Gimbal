import AppKit
import SwiftUI

struct ReadyPage: View {
    @EnvironmentObject var model: SettingsModel
    private let columns = [GridItem(.adaptive(minimum: 230), spacing: 14)]

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Ready Made", line: "Start from one of these \(PadTemplate.all.count) pads, then change anything.")
            ForEach(PadTemplate.Kind.allCases, id: \.self) { kind in
                Text(kind.rawValue).font(.system(size: 14, weight: .bold)).foregroundColor(model.hot)
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(list(kind)) { template in TemplateCard(template: template) }
                }
            }
        }
    }

    /// Apps that are installed on this Mac come first.
    private func list(_ kind: PadTemplate.Kind) -> [PadTemplate] {
        let all = PadTemplate.all.filter { $0.kind == kind }
        guard kind == .apps else { return all }
        let here = all.filter { $0.apps.contains { AppInfo.url($0) != nil } }
        let names = Set(here.map { $0.name })
        return here + all.filter { !names.contains($0.name) }
    }
}

struct TemplateCard: View {
    @EnvironmentObject var model: SettingsModel
    let template: PadTemplate

    private var app: String? { template.apps.first { AppInfo.url($0) != nil } }

    var body: some View {
        Plate(padding: 14) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 9) {
                    if let app = app, let icon = AppInfo.icon(app) {
                        Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                    } else {
                        Image(systemName: template.symbol).font(.system(size: 16, weight: .semibold))
                            .foregroundColor(model.hot).frame(width: 24, height: 24)
                    }
                    Text(template.name).font(.system(size: 14, weight: .bold)).foregroundColor(Ink.sand)
                }
                Text(template.about).font(.system(size: 11.5)).foregroundColor(Ink.muted).lineLimit(2)
                    .frame(height: 30, alignment: .topLeading)
                HStack(spacing: 7) {
                    ForEach(Array(template.buttons.enumerated()), id: \.offset) { _, action in
                        Text(action.title).font(.system(size: 9.5, weight: .semibold)).lineLimit(1)
                            .foregroundColor(Ink.sand).padding(.horizontal, 5).frame(height: 18)
                            .background(Capsule(style: .circular).fill(Ink.raised))
                    }
                }
                .frame(height: 18, alignment: .leading)
                .clipped()
                HStack {
                    if template.kind == .apps {
                        Button("Use") { model.use(template, everywhere: false) }
                            .buttonStyle(SoftButton(color: model.hot, strong: app != nil))
                        if app == nil {
                            Text("Not On This Mac").font(.system(size: 11)).foregroundColor(Ink.muted)
                        }
                    } else {
                        Button("Use Everywhere") { model.use(template, everywhere: true) }
                            .buttonStyle(SoftButton(color: model.hot, strong: true))
                    }
                }
            }
        }
    }
}

/// Everything the app can do, on one page, each with its own switch.
struct SwitchesPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Switches", line: "Everything the trackpad can do, in one list. Switch off what you do not need.")
            group("The Pad", pad)
            group("How It Behaves", behaviour)
            group("What You See And Feel", feedback)
            group("Battery And System", system)
        }
    }

    private struct Entry: Identifiable {
        let id: String
        let line: String
        let on: Binding<Bool>
        init(_ id: String, _ line: String, _ on: Binding<Bool>) {
            self.id = id
            self.line = line
            self.on = on
        }
    }

    private func group(_ title: String, _ entries: [Entry]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(model.hot)
            Plate {
                VStack(spacing: 4) {
                    ForEach(entries) { entry in SwitchRow(title: entry.id, line: entry.line, on: entry.on) }
                }
            }
        }
    }

    private var pad: [Entry] {
        let s = $model.config.switches
        return [
            Entry("Left Edge", "The slider along the left side.", s.leftSlider),
            Entry("Right Edge", "The slider along the right side.", s.rightSlider),
            Entry("Bottom Edge", "The slider along the bottom, when a layout has one.", s.bottomSlider),
            Entry("Buttons", "The row along the top. Slide across it, lift to press.", s.buttons),
            Entry("Second Action", "Rest your finger on a button for its second action.", s.holdButtons),
            Entry("Shapes", "Draw in the middle to run an action.", s.shapes),
            Entry("Run On Release", "A drawing waits until you let go of the key. Tap once to take it back.", s.onRelease),
            Entry("Closest Drawing Wins", "Off does nothing when a drawing is not clear.", s.closest),
            Entry("Two Finger Tap", "An extra action for a tap with two fingers.", s.twoFingerTap),
        ]
    }

    private var behaviour: [Entry] {
        let s = $model.config.switches
        return [
            Entry("Layouts For Apps", "Change the pad when another app is in front.", s.appLayouts),
            Entry("Hold The Pointer", "Keep the pointer still while the pad is open.", s.freezePointer),
            Entry("Click In The Middle", "A tap or press in the middle is still a click.", s.middleClicks),
            Entry("Plain Clicks", "Those clicks ignore the key you hold, so ⌘ does not turn them into a ⌘-click.", s.plainClicks),
            Entry("Typing Closes The Pad", "Shortcuts with the same key keep working as always.", s.typingCloses),
            Entry("Stay Open", "Tap the key twice to keep the pad open. Tap it again or press Esc to close.", s.latch),
        ]
    }

    private var feedback: [Entry] {
        let s = $model.config.switches
        return [
            Entry("On Screen Display", "Shows the level, the button or the shape you draw.", s.display),
            Entry("Result", "Says briefly which action ran.", s.results),
            Entry("Drawing Trail", "Shows the line while you draw a shape.", s.trail),
            Entry("Smooth Motion", "Glides and ripples. Follows Reduce Motion on your Mac too.", s.animations),
            Entry("Opening Animation", "Your drawing turns into the app that opens.", s.opening),
            Entry("Ticks In The Trackpad", "A light tap for every step.", s.haptics),
            Entry("Sounds", "A soft sound when an action runs.", s.sounds),
        ]
    }

    private var system: [Entry] {
        let s = $model.config.switches
        return [
            Entry("Rest On Low Battery", "The pad stays closed below \(model.config.feel.lowBattery)% without a charger.", s.restOnLowBattery),
            Entry("Menu Bar Icon", "Hidden? Open Gimbal from Applications to get back here.", s.menuBarIcon),
            Entry("Open At Login", "Start Gimbal when you log in.", s.openAtLogin),
            Entry("Auto Update", (GB.fromGitHub ? "Install new versions from GitHub at a quiet moment." : "Install new versions from your own server at a quiet moment."), s.autoUpdate),
            Entry("Update Notifications", "Tells you when a new version is on its way, and when it is there.", s.updateNotes),
        ]
    }
}

struct KeyPage: View {
    @EnvironmentObject var model: SettingsModel
    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 10)]

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Key", line: "The pad opens with \(model.config.trigger.title). Pick whatever your thumb likes best.")
            Plate {
                VStack(alignment: .leading, spacing: 12) {
                    FieldLabel("Click A Key. Hold ⇧ And Click To Add More Keys, Which You Then Hold Together.")
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(TriggerKey.allCases) { key in keyCap(key) }
                    }
                    Toggle("Left Or Right Does Not Matter", isOn: $model.config.trigger.eitherSide)
                        .font(.system(size: 13)).foregroundColor(Ink.sand)
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 4) {
                    ValueRow(title: "Wait Before Opening", value: $model.config.trigger.delay, range: 0...0.4) {
                        "\(Int(($0 * 1000).rounded())) ms"
                    }
                    Text("A little longer helps when you also use this key for shortcuts.")
                        .font(.system(size: 11.5)).foregroundColor(Ink.muted)
                }
            }
        }
    }

    private func keyCap(_ key: TriggerKey) -> some View {
        let chosen = model.config.trigger.keys.contains(key)
        return Button { toggle(key) } label: {
            Text(key.title).font(.system(size: 14, weight: .semibold))
                .foregroundColor(chosen ? Ink.back : Ink.sand)
                .frame(maxWidth: .infinity).frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(chosen ? model.hot : Ink.raised))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(model.warm.opacity(0.3)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func toggle(_ key: TriggerKey) {
        var keys = model.config.trigger.keys
        if !NSEvent.modifierFlags.contains(.shift) {
            keys = [key]
        } else if let i = keys.firstIndex(of: key) {
            // One key must always be left, or the pad could never open.
            if keys.count > 1 { keys.remove(at: i) }
        } else {
            keys.append(key)
        }
        model.config.trigger.keys = TriggerKey.allCases.filter { keys.contains($0) }
    }
}

struct LookPage: View {
    @EnvironmentObject var model: SettingsModel

    private var custom: Binding<Color> {
        Binding(
            get: { Color(nsColor: NSColor(hex: model.config.look.customHex)) },
            set: { model.config.look.customHex = NSColor($0).hex })
    }

    @State private var pointedAt: BackdropKind?
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Look", line: "The color and the glass of every app in Gimbal.")
            Plate {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ForEach(ThemeName.allCases) { theme in swatch(theme) }
                    }
                    if model.config.look.theme == .custom {
                        ColorPicker("Your Color", selection: custom, supportsOpacity: false)
                            .font(.system(size: 13)).foregroundColor(Ink.sand)
                    }
                }
            }
            SkinSection()
            GroupTitle("Background")
            Plate {
                VStack(alignment: .leading, spacing: 12) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 12)], spacing: 12) {
                        ForEach(Array(BackdropKind.allCases.enumerated()), id: \.element) { i, kind in behind(kind).arrive(i, rise: 10) }
                    }
                    SwitchRow(title: "Let It Move", line: "Only while this window is in front, so it costs nothing the rest of the time.", on: $model.config.look.backdropMoves)
                }
            }
            GroupTitle("Glass")
            HStack(alignment: .top, spacing: 16) {
                Plate {
                    VStack(alignment: .leading, spacing: 4) {
                        ChoiceRow(title: "Kind", items: GlassKind.allCases, name: { $0.title }, choice: $model.config.parts.glass.kind)
                        ValueRow(title: "Color In The Glass", value: $model.config.parts.glass.tint, range: 0...1, show: percent)
                        ValueRow(title: "Round Corners", value: $model.config.parts.glass.round, range: 0.3...1.4, show: percent)
                        SwitchRow(title: "Bright Edge", line: "A thin line of light around every piece.", on: $model.config.parts.glass.rim)
                        SwitchRow(title: "Moving Light", line: "The light on the edge follows your pointer.", on: $model.config.parts.glass.liveLight)
                        SwitchRow(title: "Dots", line: "Gimbal's own dot pattern inside the glass.", on: $model.config.parts.glass.dots)
                    }
                }
                GlassSample().frame(width: 220)
            }
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    /// A small window onto every background. It moves when it is the chosen one, or under the pointer: twelve at once is slow.
    private func behind(_ kind: BackdropKind) -> some View {
        let chosen = model.config.look.backdrop == kind, shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return Button {
            Haptic.tap(.line)
            withAnimation(Theme.shared.spring) { model.config.look.backdrop = kind }
        } label: {
            VStack(spacing: 6) {
                BackdropView(kind: kind, moves: model.config.look.backdropMoves && (chosen || pointedAt == kind), small: true).frame(height: 78).clipShape(shape)
                    .overlay(shape.strokeBorder(chosen ? model.hot : Ink.veil.opacity(0.18), lineWidth: chosen ? 3 : 1))
                Text(kind.title).font(.system(size: 11.5, weight: .semibold)).foregroundColor(chosen ? Ink.sand : Ink.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).lifts(1.04).accessibilityAddTraits(chosen ? .isSelected : [])
        .onHover { on in if on { pointedAt = kind } else if pointedAt == kind { pointedAt = nil } }
    }

    private func swatch(_ theme: ThemeName) -> some View {
        var look = model.config.look
        look.theme = theme
        let colors = Palette(look)
        let chosen = model.config.look.theme == theme
        return Button {
            Haptic.tap()
            withAnimation(Theme.shared.glide) { model.config.look.theme = theme }
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(LinearGradient(
                        colors: [Color(nsColor: colors.hot), Color(nsColor: colors.warm)],
                        startPoint: .top, endPoint: .bottom))
                    .frame(width: 34, height: 34)
                    .padding(4)
                    .overlay(Circle().strokeBorder(chosen ? Ink.sand : Color.clear, lineWidth: 2))
                Text(theme.title).font(.system(size: 11, weight: .semibold))
                    .foregroundColor(chosen ? Ink.sand : Ink.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).lifts(1.1)
    }
}

/// The glass as you set it, on top of one of Gimbal's own wallpapers.
struct GlassSample: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        ZStack {
            WallPicture(wall: WallID(motif: 6, palette: 0)).scaledToFill().frame(width: 220, height: 250).clipped()
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    DotRing(value: 0.68, count: 18, dot: 4).frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("68%").loud(17, .bold)
                        Text("Battery").quiet(11)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14).glass(round: 22, lift: 8, inside: true)
                Text("Liquid Glass").loud(12.5).padding(.horizontal, 16).frame(height: 34).glass(Capsule(style: .circular), strong: true, lift: 6, inside: true)
            }
            .padding(16)
        }
        .frame(height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// The small display that shows what your finger does on the trackpad.
struct DisplayPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Display", line: "What you see on the screen while the pad is open.")
            Plate {
                VStack(alignment: .leading, spacing: 4) {
                    ChoiceRow(title: "Display Shows", items: DisplayStyle.allCases, name: { $0.title }, choice: $model.config.look.style)
                    ChoiceRow(title: "After Drawing", items: DrawingStyle.allCases, name: { $0.title }, choice: $model.config.look.drawing)
                    ChoiceRow(title: "Place", items: DisplayPlace.allCases, name: { $0.title }, choice: $model.config.look.place)
                    ValueRow(title: "Size", value: $model.config.look.scale, range: 0.7...1.6, show: percent)
                    ValueRow(title: "Background", value: $model.config.look.opacity, range: 0.4...1, show: percent)
                    Divider().padding(.vertical, 6)
                    SwitchRow(title: "Dot Field", line: "Dots that light up around your finger.", on: $model.config.look.dots)
                    SwitchRow(title: "Names Under Buttons", line: "Turn off for symbols only.", on: $model.config.look.labels)
                }
            }
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
}

struct FeelPage: View {
    @EnvironmentObject var model: SettingsModel

    private var battery: Binding<Double> {
        Binding(
            get: { Double(model.config.feel.lowBattery) },
            set: { model.config.feel.lowBattery = Int($0.rounded()) })
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Feel", line: "Fine tune the pad to your hands.")
            Plate {
                VStack(alignment: .leading, spacing: 4) {
                    ValueRow(title: "Width Of The Edges", value: $model.config.feel.edge, range: 0.07...0.24, show: percent)
                    ValueRow(title: "Height Of The Rows", value: $model.config.feel.row, range: 0.12...0.32, show: percent)
                    ValueRow(title: "Rest For Second Action", value: $model.config.feel.holdTime, range: 0.25...1) {
                        String(format: "%.2f s", $0)
                    }
                    ValueRow(title: "Shapes Must Match", value: $model.config.feel.strictness, range: 0...1) {
                        $0 < 0.34 ? "Roughly" : ($0 < 0.67 ? "Well" : "Exactly")
                    }
                    ChoiceRow(title: "Tick Strength", items: HapticStrength.allCases, name: { $0.title }, choice: $model.config.feel.haptic)
                    ValueRow(title: "Low Battery Is Below", value: battery, range: 5...50) { "\(Int($0.rounded()))%" }
                }
            }
            Button("Feel A Tick") {
                TouchReader.shared.start()
                if !TouchReader.shared.tick(model.config.feel.haptic.pattern) {
                    NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                }
                TouchReader.shared.stop()
            }
            .buttonStyle(SoftButton(color: model.hot))
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
}

struct QuietPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                PageTitle(title: "Quiet Apps", line: "The pad never opens in these apps. Handy for games.")
                Spacer()
                AppMenu(title: "Add App") { id in
                    if !model.config.quietApps.contains(id) { model.config.quietApps.append(id) }
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 8) {
                    if model.config.quietApps.isEmpty {
                        Text("No quiet apps yet.").font(.system(size: 13)).foregroundColor(Ink.muted)
                    }
                    ForEach(model.config.quietApps, id: \.self) { id in
                        HStack {
                            AppChip(id: id).font(.system(size: 13, weight: .medium)).foregroundColor(Ink.sand)
                            Spacer()
                            Button("Remove") { model.config.quietApps.removeAll { $0 == id } }
                                .buttonStyle(SoftButton(color: model.hot))
                        }
                    }
                }
            }
        }
    }
}

struct AboutPage: View {
    @EnvironmentObject var model: SettingsModel
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "About", line: "Gimbal \(GB.version). No account and no tracking.")
            HStack(spacing: 14) {
                fact("Memory", model.status.running ? String(format: "%.0f MB", model.status.memory + model.parts.memory) : "–",
                     "Used by all your apps together")
                fact("Processor", average, "Average since it started")
                fact("Permission", model.status.trusted ? "Allowed" : "Missing", "Accessibility")
            }
            UpdateCard()
            Plate {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Backup").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.sand)
                    HStack(spacing: 10) {
                        Button("Save Everything…") { model.exportAll() }.buttonStyle(SoftButton(color: model.hot))
                        Button("Bring Back…") { model.importFile() }.buttonStyle(SoftButton(color: model.hot))
                        Button("Reset Everything") { asking = true }.buttonStyle(SoftButton(color: model.hot))
                            .confirmationDialog("Reset every setting, layout and shape?", isPresented: $asking) {
                                Button("Reset Everything", role: .destructive) { reset() }
                            }
                    }
                    Text("Changed your mind after a reset? Press ⌘Z.").font(.system(size: 11.5)).foregroundColor(Ink.muted)
                }
            }
        }
    }

    private var average: String {
        guard model.status.running, model.status.uptime > 1 else { return "–" }
        let second = model.parts.uptime > 1 ? model.parts.cpu / model.parts.uptime * 100 : 0
        return String(format: "%.2f%%", model.status.cpu / model.status.uptime * 100 + second)
    }

    private func reset() {
        var fresh = Config()
        fresh.welcomed = true
        model.layoutID = PadLayout.everywhereID
        model.part = .left
        model.config = fresh
    }

    private func fact(_ title: String, _ value: String, _ line: String) -> some View {
        Plate {
            VStack(alignment: .leading, spacing: 5) {
                FieldLabel(title)
                Text(value).font(.system(size: 24, weight: .bold).monospacedDigit()).foregroundColor(model.hot)
                Text(line).font(.system(size: 11)).foregroundColor(Ink.muted)
            }
        }
    }
}

struct UpdateCard: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        Plate {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(Ink.sand)
                        Text(line).font(.system(size: 12)).foregroundColor(Ink.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    if model.update.busy {
                        ProgressView().controlSize(.small)
                    } else if !GB.updateHost.isEmpty {
                        Button(button) { model.updateNow() }
                            .buttonStyle(SoftButton(color: model.hot, strong: model.update.phase == .waiting))
                            .disabled(!model.status.running)
                    }
                }
                Divider()
                SwitchRow(title: "Auto Update", line: (GB.fromGitHub ? "Install new versions from GitHub at a quiet moment." : "Install new versions from your own server at a quiet moment."),
                          on: $model.config.switches.autoUpdate)
                SwitchRow(title: "Update Notifications", line: "Tells you when a new version is on its way, and when it is there.",
                          on: $model.config.switches.updateNotes)
            }
        }
    }

    private var button: String {
        switch model.update.phase {
        case .waiting: return "Update Now"
        case .failed: return "Try Again"
        default: return "Check Now"
        }
    }

    private var title: String {
        let new = model.update.version
        if model.update.busy { return "Installing Version \(new)" }
        switch model.update.phase {
        case .waiting: return "Version \(new) Is Ready"
        case .failed: return "Version \(new) Did Not Install"
        case .updated: return "Updated To Version \(GB.version)"
        case .offline: return GB.fromGitHub ? "GitHub Is Not Reachable" : "Your Server Is Not Reachable"
        default: return "Version \(GB.version)"
        }
    }

    private var line: String {
        if GB.updateHost.isEmpty { return "This copy was built without an update address." }
        if model.update.busy { return GB.fromGitHub ? "This takes a moment. Gimbal restarts when it is done." : "Your Mac builds it itself, which takes a few minutes. Gimbal restarts when it is done." }
        let notes = model.update.notes
        switch model.update.phase {
        case .waiting: return notes.isEmpty ? "It installs by itself when settings are closed." : notes
        case .failed: return "You still have the version that worked."
        case .updated: return notes.isEmpty ? "You have the newest version." : notes
        case .offline: return "Gimbal tries again later."
        case .never: return "Gimbal looks a few times a day."
        default: return "You have the newest version."
        }
    }
}
