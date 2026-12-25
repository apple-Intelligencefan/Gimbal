import AppKit
import SwiftUI

// MARK: - What's New

/// Sits on top of the first page after an update. It covers nothing, and one click puts it away.
struct NewsCard: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        if let release = News.newest {
            Plate {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Image(systemName: "sparkles").foregroundColor(model.hot)
                        Text("New In \(GB.version)").font(.system(size: 16, weight: .bold)).foregroundColor(Ink.sand)
                        Spacer()
                        Button("Got It") { withAnimation(Theme.shared.spring) { model.sawNews() } }.buttonStyle(SoftButton(color: model.hot, strong: true))
                    }
                    NewsList(items: Array(release.items.prefix(6)))
                    if release.items.count > 6 {
                        Button("And \(release.items.count - 6) More") { model.place = .news }.buttonStyle(SoftButton(color: model.hot))
                    }
                }
            }
        }
    }
}

struct NewsList: View {
    @EnvironmentObject var model: SettingsModel
    let items: [News.Item]
    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 18, alignment: .topLeading)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 13) {
            ForEach(items) { item in
                HStack(alignment: .top, spacing: 11) {
                    Image(systemName: item.symbol).font(.system(size: 15, weight: .semibold)).foregroundColor(model.hot).frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.system(size: 13, weight: .bold)).foregroundColor(Ink.sand)
                        Text(item.line).font(.system(size: 11.5)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }
}

struct NewsPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            PageTitle(title: "What's New", line: "Everything that changed, version by version.")
            UpdateCard()
            if model.update.phase == .waiting || model.update.busy, !model.update.notes.isEmpty {
                Plate {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Coming In \(model.update.version)").font(.system(size: 14, weight: .bold)).foregroundColor(model.hot)
                        Text(model.update.notes).font(.system(size: 12.5)).foregroundColor(Ink.sand).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            ForEach(News.all) { release in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    GroupTitle("Version \(release.version)")
                    Text(release.day).font(.system(size: 11.5)).foregroundColor(Ink.muted)
                }
                Plate { NewsList(items: release.items) }
            }
        }
        .onAppear { model.sawNews() }
    }
}

// MARK: - Feedback

struct FeedbackPage: View {
    @EnvironmentObject var model: SettingsModel
    @State private var kind = Feedback.Kind.idea
    @State private var title = ""
    @State private var text = ""
    @State private var details = true

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Feedback", line: "An idea, a problem, or something you like. The maker of Gimbal reads all of it.")
            Plate {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Kind", selection: $kind) { ForEach(Feedback.Kind.allCases) { Text($0.rawValue).tag($0) } }.labelsHidden().pickerStyle(.segmented)
                    TextField("In A Few Words", text: $title).textFieldStyle(.roundedBorder).font(.system(size: 14))
                    TextEditor(text: $text).font(.system(size: 13)).foregroundColor(Ink.sand).scrollContentBackground(.hidden)
                        .padding(8).frame(height: 170)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Ink.veil.opacity(0.06)))
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty { Text("Tell More").font(.system(size: 13)).foregroundColor(Ink.muted).padding(14).allowsHitTesting(false) }
                        }
                    SwitchRow(title: "Add My Versions", line: Feedback.details, on: $details)
                }
            }
            HStack(spacing: 10) {
                Button("Send On GitHub") {
                    guard let page = Feedback.link(kind, title, text, details: details ? Feedback.details : "") else { return }
                    NSWorkspace.shared.open(page)
                    model.message = "One more click on the page that opened."
                }
                .buttonStyle(SoftButton(color: model.hot, strong: true)).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Read All Feedback") { NSWorkspace.shared.open(Feedback.folder) }.buttonStyle(SoftButton(color: model.hot))
            }
            Text("A page on GitHub opens with your words in it. You need a free GitHub account, and nothing is sent before you press Create there. Everyone can read it, so leave out private things.")
                .font(.system(size: 12)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Music app

struct PlayersPage: View {
    @EnvironmentObject var model: SettingsModel

    private var everywhere: Binding<String> {
        Binding(get: { model.config.players.everywhere.rawValue }, set: { model.config.players.everywhere = PlayerChoice(rawValue: $0) ?? .auto })
    }

    private func own(_ key: WritableKeyPath<PlayerSettings, PlayerChoice?>) -> Binding<String> {
        Binding(get: { model.config.players[keyPath: key]?.rawValue ?? "" }, set: { model.config.players[keyPath: key] = PlayerChoice(rawValue: $0) })
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Music App", line: "The app that play, next and skip are for.")
            Plate {
                VStack(spacing: 4) {
                    row("Everywhere", "Whatever Plays follows the app that makes sound. A choice always goes to that app.", everywhere, same: false)
                }
            }
            GroupTitle("Different For")
            Plate {
                VStack(spacing: 4) {
                    row("Trackpad", "Buttons, the bottom edge and drawings.", own(\.trackpad), same: true)
                    Divider()
                    row("Now Playing", "The card in the Dock, the notch, the menu bar and on your desktop.", own(\.cards), same: true)
                }
            }
            Text("Want another app for just one button or drawing? Choose Play, Next or Skip for it, and pick the app right there. macOS asks once if Gimbal may control the app.")
                .font(.system(size: 12)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ title: String, _ line: String, _ choice: Binding<String>, same: Bool) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand)
                Text(line).font(.system(size: 11.5)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Picker(title, selection: choice) {
                if same { Text("Same As Everywhere").tag("") }
                ForEach(PlayerChoice.allCases) { player in
                    Text(player.app == nil || AppInfo.url(player.app ?? "") != nil ? player.title : "\(player.title) (Not Installed)").tag(player.rawValue)
                }
            }
            .labelsHidden().frame(width: 210)
        }
        .padding(.vertical, 5)
    }
}

// MARK: - Light, dark or a color

struct SkinSection: View {
    @EnvironmentObject var model: SettingsModel
    @State private var more = false

    var body: some View {
        GroupTitle("Light Or Dark")
        Plate {
            VStack(alignment: .leading, spacing: 10) {
                line("Everything", $model.config.skin)
                if more || !model.config.skins.isEmpty {
                    Divider()
                    ForEach(places) { place in own(place) }
                } else {
                    Button("Choose For Each App") { withAnimation(Theme.shared.spring) { more = true } }.buttonStyle(SoftButton(color: model.hot))
                }
            }
        }
    }

    private var places: [SkinPlace] { SkinPlace.allCases.filter { place in place.part.map { model.config.parts.added.contains($0) } ?? true } }

    private func own(_ place: SkinPlace) -> some View {
        HStack(spacing: 12) {
            if model.config.skins[place.rawValue] != nil {
                line(place.title, Binding(get: { model.config.skin(of: place) }, set: { model.config.skins[place.rawValue] = $0 }))
                Button { model.config.skins[place.rawValue] = nil } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain).foregroundColor(Ink.muted).help("Like everything else").accessibilityLabel("Like everything else")
            } else {
                Text(place.title).font(.system(size: 13)).foregroundColor(Ink.sand)
                Spacer()
                Text("Like Everything Else").font(.system(size: 11.5)).foregroundColor(Ink.muted)
                Button("Change") { model.config.skins[place.rawValue] = model.config.skin }.buttonStyle(SoftButton(color: model.hot))
            }
        }
        .frame(minHeight: 28)
    }

    private func line(_ title: String, _ skin: Binding<Skin>) -> some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand).frame(width: 130, alignment: .leading)
            Picker(title, selection: skin.mode) { ForEach(SkinMode.allCases) { Text($0.title).tag($0) } }.labelsHidden().pickerStyle(.segmented)
            if skin.wrappedValue.mode == .color {
                ColorPicker(title, selection: Binding(
                    get: { Color(nsColor: NSColor(hex: skin.wrappedValue.hex)) }, set: { skin.wrappedValue.hex = NSColor($0).hex }), supportsOpacity: false).labelsHidden()
            }
        }
    }
}

// MARK: - Ready made drawings

/// Pick a letter or a sign, say what it does, and it is on your pad.
struct LibrarySheet: View {
    @EnvironmentObject var model: SettingsModel
    let close: () -> Void
    @State private var chosen: ShapeLibrary.Drawing?
    @State private var action = PadAction()
    private let columns = [GridItem(.adaptive(minimum: 62), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageTitle(title: "Ready-Made Drawings", line: "Draw it in one line and start at the bright dot. It does not have to be neat.")
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    FieldLabel("Letters")
                    grid(ShapeLibrary.all.filter { $0.isLetter })
                    FieldLabel("Figures")
                    grid(ShapeLibrary.all.filter { !$0.isLetter })
                }
            }
            .frame(height: 330)
            HStack(spacing: 10) {
                if let chosen = chosen {
                    Text(chosen.name).font(.system(size: 14, weight: .bold)).foregroundColor(Ink.sand)
                    if chosen.isLetter {
                        let apps = InstalledApps.starting(with: chosen.name)
                        Menu("Apps With \(chosen.name)") {
                            ForEach(apps, id: \.self) { app in Button(InstalledApps.name(app)) { action = PadAction(.open, app.path) } }
                        }
                        .menuStyle(.borderlessButton).fixedSize().disabled(apps.isEmpty)
                    }
                    ActionField(action: $action)
                } else {
                    Text("Click a drawing first.").font(.system(size: 12.5)).foregroundColor(Ink.muted)
                    Spacer()
                }
            }
            .frame(height: 34)
            HStack {
                Spacer()
                Button("Done", action: close).buttonStyle(SoftButton(color: model.hot))
                Button("Add To My Pad", action: add).buttonStyle(SoftButton(color: model.hot, strong: true)).disabled(chosen == nil || action.isEmpty)
            }
        }
        .padding(22).frame(width: 600).background(Ink.back).dressed(.settings)
    }

    private func grid(_ list: [ShapeLibrary.Drawing]) -> some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(list) { one in
                let on = chosen == one
                Button { pick(one) } label: {
                    VStack(spacing: 3) {
                        ShapePicture(points: one.points, color: on ? model.hot : model.warm, line: 2.4).frame(width: 40, height: 40)
                        Text(one.name).font(.system(size: 10, weight: .semibold)).foregroundColor(on ? Ink.sand : Ink.muted).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(on ? model.hot.opacity(0.2) : Ink.panel))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(on ? model.hot : Color.clear, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(one.name)
            }
        }
    }

    private func pick(_ one: ShapeLibrary.Drawing) {
        chosen = one
        action = PadAction()
        if one.isLetter, let app = InstalledApps.starting(with: one.name).first { action = PadAction(.open, app.path) }
    }

    private func add() {
        guard let one = chosen else { return }
        let new = PadShape(name: one.name, samples: [one.points], action: action)
        // Two drawings that look the same would get in each other's way, so the older one rests.
        let twin = Recognizer.clash(new.samples, with: model.layout.shapes)
        if let twin = twin, let i = model.layout.shapes.firstIndex(where: { $0.id == twin.id }) { model.layout.shapes[i].on = false }
        model.layout.shapes.append(new)
        model.message = twin.map { "\(one.name) is added. \($0.name) looks the same, so that one is off now." } ?? "\(one.name) is added. Hold \(model.config.trigger.title) and draw it."
        chosen = nil
    }
}

/// The apps on this Mac, for a letter that opens one.
enum InstalledApps {
    private static let all: [URL] = {
        let files = FileManager.default
        let places = ["/Applications", "/System/Applications", "/System/Applications/Utilities", files.homeDirectoryForCurrentUser.path + "/Applications"]
        return places.flatMap { place in
            ((try? files.contentsOfDirectory(at: URL(fileURLWithPath: place), includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "app" }
        }
    }()

    static func name(_ app: URL) -> String { app.deletingPathExtension().lastPathComponent }

    /// Your own apps before Apple's, and for a C that is Claude first.
    static func starting(with letter: String) -> [URL] {
        func rank(_ app: URL) -> Int { name(app) == "Claude" ? 0 : (app.path.hasPrefix("/System") ? 2 : 1) }
        return all.filter { name($0).uppercased().hasPrefix(letter.uppercased()) }
            .sorted { rank($0) != rank($1) ? rank($0) < rank($1) : name($0).localizedCaseInsensitiveCompare(name($1)) == .orderedAscending }
    }
}

// MARK: - The desktop as a map

/// Your screen in small. Every widget can be moved, made larger, or turned into another one.
struct DesktopMap: View {
    @EnvironmentObject var model: SettingsModel
    @State private var chosen: String?
    @State private var dragged: (id: String, x: Double, y: Double)?

    private var screen: CGSize { NSScreen.screens.first?.frame.size ?? CGSize(width: 1440, height: 900) }
    private var bar: Double {
        guard let screen = NSScreen.screens.first else { return 25 }
        return Double(screen.frame.maxY - screen.visibleFrame.maxY)
    }

    var body: some View {
        Plate(padding: 12) {
            VStack(spacing: 12) {
                GeometryReader { box in
                    let scale = box.size.width / max(1, screen.width)
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LinearGradient(
                            colors: [model.warm.opacity(0.5), Ink.back, model.hot.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .onTapGesture { chosen = nil }
                        Rectangle().fill(Ink.back.opacity(0.5)).frame(height: CGFloat(bar) * scale)
                        ForEach(model.config.parts.widgets.items) { item in tile(item, scale) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Ink.veil.opacity(0.2)))
                    .coordinateSpace(name: "map")
                }
                .aspectRatio(screen.width / max(1, screen.height), contentMode: .fit)
                .frame(maxWidth: 640)
                controls.frame(height: 30)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func tile(_ item: PlacedGadget, _ scale: CGFloat) -> some View {
        let on = chosen == item.id, moving = dragged?.id == item.id
        let x = moving ? dragged!.x : item.x, y = moving ? dragged!.y : item.y
        let wide = CGFloat(item.size.width) * scale, high = CGFloat(item.size.height) * scale
        return VStack(spacing: 3) {
            Image(systemName: item.gadget.symbol).font(.system(size: min(wide, high) * 0.3, weight: .semibold)).foregroundColor(model.hot)
            if high > 40 { Text(item.gadget.title).font(.system(size: 9.5, weight: .semibold)).foregroundColor(Ink.sand).lineLimit(1).padding(.horizontal, 3) }
        }
        .frame(width: wide, height: high)
        .background(RoundedRectangle(cornerRadius: 26 * scale, style: .continuous).fill(Ink.panel.opacity(0.88)))
        .overlay(RoundedRectangle(cornerRadius: 26 * scale, style: .continuous).strokeBorder(on ? model.hot : Ink.veil.opacity(0.25), lineWidth: on ? 2 : 1))
        .shadow(color: .black.opacity(moving ? 0.4 : 0), radius: 6, y: 3)
        .contentShape(Rectangle())
        .position(x: CGFloat(x) * scale + wide / 2, y: CGFloat(y) * scale + high / 2)
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("map"))
            .onChanged { move in
                chosen = item.id
                guard hypot(move.translation.width, move.translation.height) > 3 || moving else { return }
                dragged = (item.id, item.x + Double(move.translation.width / scale), item.y + Double(move.translation.height / scale))
            }
            .onEnded { _ in
                guard let spot = dragged, spot.id == item.id else { return }
                let end = place(spot.x, spot.y, item.size)
                edit(item.id) {
                    $0.x = end.x
                    $0.y = end.y
                }
                dragged = nil
            })
        .accessibilityLabel("\(item.gadget.title), \(item.size.title)")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var controls: some View {
        if let item = model.config.parts.widgets.items.first(where: { $0.id == chosen }) {
            HStack(spacing: 12) {
                Menu {
                    ForEach(GadgetGroup.allCases) { group in
                        Menu(group.rawValue) {
                            ForEach(Gadget.allCases.filter { $0.group == group }) { gadget in Button(gadget.title) { edit(item.id) { $0.gadget = gadget } } }
                        }
                    }
                } label: { Label(item.gadget.title, systemImage: item.gadget.symbol) }
                    .menuStyle(.borderlessButton).fixedSize().help("Turn it into another widget")
                Picker("Size", selection: Binding(get: { item.size }, set: { resize(item, $0) })) { ForEach(GadgetSize.allCases) { Text($0.title).tag($0) } }
                    .labelsHidden().pickerStyle(.segmented).frame(width: 210)
                Spacer()
                Button("Remove") {
                    model.config.parts.widgets.items.removeAll { $0.id == item.id }
                    chosen = nil
                }
                .buttonStyle(SoftButton(color: model.hot))
            }
        } else {
            Text(model.config.parts.widgets.items.isEmpty ? "No widgets yet. Add some below." : "Drag a widget to its place. Click one to change it.")
                .font(.system(size: 12)).foregroundColor(Ink.muted)
        }
    }

    private func place(_ x: Double, _ y: Double, _ size: GadgetSize) -> (x: Double, y: Double) {
        WidgetSettings.settled(x, y, size, snap: model.config.parts.widgets.snap, width: Double(screen.width), height: Double(screen.height), bar: bar)
    }

    /// A larger one may not hang off the screen.
    private func resize(_ item: PlacedGadget, _ size: GadgetSize) {
        let spot = place(item.x, item.y, size)
        edit(item.id) {
            $0.size = size
            $0.x = spot.x
            $0.y = spot.y
        }
    }

    private func edit(_ id: String, _ change: (inout PlacedGadget) -> Void) {
        guard let i = model.config.parts.widgets.items.firstIndex(where: { $0.id == id }) else { return }
        change(&model.config.parts.widgets.items[i])
    }
}

// MARK: - Color Scan

struct ColorsPage: View {
    @EnvironmentObject var model: SettingsModel
    @State private var book = ScanBook()
    private let hasSensor = LightSensor.shared != nil && CGDisplayIsBuiltin(Light.display) != 0
    private var gauge: Bool { hasSensor && model.config.parts.colors.sensor }
    private var gaugeTitle: String { hasSensor ? "Your Mac Has A Color Sensor" : "This Mac Measures With The Camera" }
    private var gaugeLine: String {
        if gauge { return "It sits next to the camera and measures the light itself, so the colors are far more exact. The camera stays off." }
        if hasSensor { return "It is switched off below, so the camera measures now. Lay things on white paper." }
        return "It has no color sensor that Gimbal can read. Lay things on white paper, and the camera gets close to the real color too."
    }
    private var gaugeCard: some View {
        HStack(spacing: 14) {
            Image(systemName: gauge ? "sensor.fill" : "camera.fill").font(.system(size: 22, weight: .semibold)).foregroundColor(model.hot).frame(width: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(gaugeTitle).font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.sand)
                Text(gaugeLine).font(.system(size: 12)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 10)]

    var body: some View {
        let colors = $model.config.parts.colors
        LazyVStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Button { model.openColors() } label: { Label("Scan A Color", systemImage: "camera.filters") }.buttonStyle(SoftButton(color: model.hot, strong: true))
                Text("Opens on top of your whole screen. Esc closes it.").font(.system(size: 12)).foregroundColor(Ink.muted)
            }
            Plate { gaugeCard }
            Plate {
                VStack(spacing: 4) {
                    ShortcutRow(title: "Shortcut", line: "Starts a scan from any app.", keys: colors.shortcut)
                    if hasSensor { SwitchRow(title: "Use The Color Sensor", line: "Off means that the camera measures, against white paper.", on: colors.sensor) }
                    SwitchRow(title: "Copy At Once", line: "The code of the color is on your clipboard right after the scan.", on: colors.copyAtOnce)
                    SwitchRow(title: "Three Scans", line: "Scan the same thing three times. The two that agree count.", on: colors.threeTimes)
                    SwitchRow(title: "Full Brightness", line: "Lights up what you hold. Afterwards your screen is as bright as it was. The color sensor always needs it.", on: colors.fullLight)
                    ChoiceRow(title: "Animation", items: Pour.allCases, name: { $0.title }, choice: colors.pour)
                    ChoiceRow(title: "Color Page To Share", items: ColorSite.allCases, name: { $0.title }, choice: colors.site)
                }
            }
            GroupTitle("Color History")
            if book.entries.isEmpty {
                Text("No colors yet.").font(.system(size: 12)).foregroundColor(Ink.muted)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(book.entries) { entry in
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString("#" + entry.hex, forType: .string)
                        model.message = "#\(entry.hex) is copied."
                    } label: {
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(nsColor: NSColor(hex: entry.hex))).frame(height: 54)
                            Text("#" + entry.hex).font(.system(size: 11.5, weight: .semibold, design: .monospaced)).foregroundColor(Ink.sand)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help("\(entry.tint.name). Click to copy.")
                }
            }
            Text("The camera is only on while it measures, and no picture is ever kept. During a scan Night Shift and True Tone are off, and afterwards they are the way you had them. For paint or print, check the color against a real sample.")
                .font(.system(size: 12)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { book = ScanBook.load() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in book = ScanBook.load() }
    }
}
