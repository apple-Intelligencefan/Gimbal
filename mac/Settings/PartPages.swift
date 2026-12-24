import AppKit
import SwiftUI

/// A name above a group of settings.
struct GroupTitle: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View { Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(model.hot) }
}

/// Chooses which widgets something shows, and in which order.
struct GadgetEditor: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    @Binding var items: [Gadget]
    var fits: (Gadget) -> Bool = { _ in true }
    private let columns = [GridItem(.adaptive(minimum: 178), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                GroupTitle(title)
                Spacer()
                Menu("Add Widget") {
                    ForEach(GadgetGroup.allCases) { group in
                        let list = Gadget.allCases.filter { $0.group == group && fits($0) && !items.contains($0) }
                        if !list.isEmpty {
                            Menu(group.rawValue) { ForEach(list) { gadget in Button(gadget.title) { items.append(gadget) } } }
                        }
                    }
                }
                .menuStyle(.borderlessButton).fixedSize()
            }
            Plate(padding: 12) {
                if items.isEmpty { Text("No widgets yet.").font(.system(size: 12)).foregroundColor(Ink.muted) }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.element) { i, gadget in chip(gadget, i) }
                }
            }
        }
    }

    private func chip(_ gadget: Gadget, _ i: Int) -> some View {
        HStack(spacing: 7) {
            Image(systemName: gadget.symbol).foregroundColor(model.hot).frame(width: 18)
            Text(gadget.title).foregroundColor(Ink.sand).lineLimit(1)
            Spacer(minLength: 0)
            small("chevron.left", "Move Forward") { items.swapAt(i, i - 1) }.disabled(i == 0)
            small("chevron.right", "Move Back") { items.swapAt(i, i + 1) }.disabled(i == items.count - 1)
            small("xmark", "Remove") { items.removeAll { $0 == gadget } }
        }
        .font(.system(size: 12, weight: .semibold))
        .padding(.horizontal, 10).frame(height: 34)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.07)))
        .help(gadget.line)
    }

    private func small(_ symbol: String, _ name: String, _ work: @escaping () -> Void) -> some View {
        Button(action: work) { Image(systemName: symbol).font(.system(size: 9, weight: .bold)).foregroundColor(Ink.muted).frame(width: 14, height: 20).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityLabel(name)
    }
}

/// A shortcut that can also be empty.
struct ShortcutRow: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    let line: String
    @Binding var keys: String

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand)
                Text(line).font(.system(size: 11.5)).foregroundColor(Ink.muted)
            }
            Spacer()
            KeyRecorder(value: $keys).frame(width: 190)
        }
        .padding(.vertical, 4)
    }
}

/// Apps in a list, with a way to add and remove them.
struct AppList: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    let empty: String
    @Binding var apps: [String]
    var ordered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                GroupTitle(title)
                Spacer()
                AppMenu(title: "Add App") { id in if !apps.contains(id) { apps.append(id) } }
            }
            Plate(padding: 12) {
                VStack(spacing: 6) {
                    if apps.isEmpty { Text(empty).font(.system(size: 12)).foregroundColor(Ink.muted).frame(maxWidth: .infinity, alignment: .leading) }
                    ForEach(Array(apps.enumerated()), id: \.element) { i, id in
                        HStack(spacing: 10) {
                            AppChip(id: id).font(.system(size: 13, weight: .medium)).foregroundColor(Ink.sand)
                            Spacer()
                            if ordered {
                                Button { apps.swapAt(i, i - 1) } label: { Image(systemName: "chevron.up") }.disabled(i == 0).accessibilityLabel("Move Up")
                                Button { apps.swapAt(i, i + 1) } label: { Image(systemName: "chevron.down") }.disabled(i == apps.count - 1).accessibilityLabel("Move Down")
                            }
                            Button { apps.removeAll { $0 == id } } label: { Image(systemName: "xmark") }.accessibilityLabel("Remove")
                        }
                        .buttonStyle(.plain).foregroundColor(Ink.muted).frame(height: 26)
                    }
                }
            }
        }
    }
}

private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
private func points(_ value: Double) -> String { "\(Int(value.rounded()))" }

struct DockPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        let dock = $model.config.parts.dock
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(alignment: .leading, spacing: 4) {
                    ValueRow(title: "Size", value: dock.size, range: 32...84, show: points)
                    ChoiceRow(title: "Under The Pointer", items: DockHover.allCases, name: { $0.title }, choice: dock.hover)
                    ChoiceRow(title: "Place", items: DockAlign.allCases, name: { $0.title }, choice: dock.align)
                    ChoiceRow(title: "Hides", items: DockHiding.allCases, name: { $0 == .never ? "Never" : $0.title }, choice: dock.hiding)
                }
            }
            Plate {
                VStack(spacing: 4) {
                    SwitchRow(title: "Separate Pieces", line: "Apps, widgets and the Trash each get their own piece of glass.", on: dock.pieces)
                    SwitchRow(title: "Open Apps", line: "Also shows apps that are open but not in your Dock.", on: dock.openApps)
                    SwitchRow(title: "Dots For Open Apps", line: "A dot under every open app, a stripe under the one in front.", on: dock.openDots)
                    SwitchRow(title: "Names", line: "Shows the name above the app you point at.", on: dock.names)
                    SwitchRow(title: "Downloads", line: "Your newest files, ready to open or drag.", on: dock.downloads)
                    SwitchRow(title: "Trash", line: "Drop files on it to throw them away.", on: dock.trash)
                    SwitchRow(title: "Scroll On Widgets", line: "Scroll on Sound for the volume or on Timer to set it.", on: dock.scrollGadgets)
                    SwitchRow(title: "Hide Apple's Dock", line: "It comes back exactly as it was when you switch this off.", on: dock.hideApple)
                }
            }
            if model.config.parts.dock.apps.isEmpty {
                HStack(spacing: 12) {
                    Text("The same apps as in Apple's Dock.").font(.system(size: 12.5)).foregroundColor(Ink.muted)
                    Button("Choose My Own") { model.config.parts.dock.apps = ["com.apple.finder"] + AppleDock.apps }.buttonStyle(SoftButton(color: model.hot))
                }
            } else {
                AppList(title: "Apps", empty: "", apps: dock.apps, ordered: true)
            }
            GadgetEditor(title: "Widgets In The Dock", items: dock.gadgets)
            if AppleDock.isHidden {
                Button("Bring Apple's Dock Back") {
                    model.config.parts.dock.hideApple = false
                    model.saveNow()
                    AppleDock.restore()
                }
                .buttonStyle(SoftButton(color: model.hot))
            }
        }
    }
}

struct IslandPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        let island = $model.config.parts.island
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    ValueRow(title: "Width", value: island.width, range: 110...320, show: points)
                    SwitchRow(title: "Open When You Point", line: "Off means it opens with a click.", on: island.hover)
                    SwitchRow(title: "Live", line: "Shows your music, timer or stopwatch while it runs.", on: island.live)
                }
            }
            GroupTitle("Signs")
            Plate {
                VStack(spacing: 4) {
                    SwitchRow(title: "Volume", line: "In place of the square that macOS shows.", on: island.volumeSign)
                    SwitchRow(title: "Brightness", line: "In place of the square that macOS shows.", on: island.lightSign)
                    SwitchRow(title: "Caps Lock", line: "Tells you when it goes on or off.", on: island.capsSign)
                    SwitchRow(title: "Charger", line: "When you connect or disconnect it.", on: island.powerSign)
                    SwitchRow(title: "Internet", line: "When the connection drops or comes back.", on: island.netSign)
                    SwitchRow(title: "Microphone", line: "An orange dot while an app listens.", on: island.micSign)
                }
            }
            GadgetEditor(title: "Tabs", items: island.tabs)
        }
    }
}

struct WidgetsPage: View {
    @EnvironmentObject var model: SettingsModel
    @State private var group: GadgetGroup = .time
    private let columns = [GridItem(.adaptive(minimum: 230), spacing: 12)]

    var body: some View {
        let widgets = $model.config.parts.widgets
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    SwitchRow(title: "Lock", line: "Widgets stay where they are.", on: widgets.locked)
                    SwitchRow(title: "Snap", line: "Lines them up when you let go.", on: widgets.snap)
                    SwitchRow(title: "Every Space", line: "The same widgets on every desktop.", on: widgets.everySpace)
                }
            }
            HStack {
                GroupTitle("On Your Desktop")
                Spacer()
                Text("Drag a widget to move it. Right click it for more.").font(.system(size: 11.5)).foregroundColor(Ink.muted)
            }
            Plate(padding: 12) {
                VStack(spacing: 6) {
                    if model.config.parts.widgets.items.isEmpty {
                        Text("No widgets yet. Add some below.").font(.system(size: 12)).foregroundColor(Ink.muted).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(widgets.items) { item in
                        HStack(spacing: 10) {
                            Image(systemName: item.wrappedValue.gadget.symbol).foregroundColor(model.hot).frame(width: 20)
                            Text(item.wrappedValue.gadget.title).font(.system(size: 13, weight: .medium)).foregroundColor(Ink.sand)
                            Spacer()
                            Picker("Size", selection: item.size) { ForEach(GadgetSize.allCases) { Text($0.title).tag($0) } }
                                .labelsHidden().pickerStyle(.segmented).frame(width: 200)
                            Button { model.config.parts.widgets.items.removeAll { $0.id == item.wrappedValue.id } } label: { Image(systemName: "xmark") }
                                .buttonStyle(.plain).foregroundColor(Ink.muted).accessibilityLabel("Remove")
                        }
                    }
                }
            }
            GroupTitle("Add A Widget")
            Picker("Group", selection: $group) { ForEach(GadgetGroup.allCases) { Text($0.rawValue).tag($0) } }.labelsHidden().pickerStyle(.segmented)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(Gadget.allCases.filter { $0.group == group }) { gadget in card(gadget) }
            }
            WidgetChoices()
        }
    }

    private func card(_ gadget: Gadget) -> some View {
        Plate(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 9) {
                    Image(systemName: gadget.symbol).font(.system(size: 16, weight: .semibold)).foregroundColor(model.hot).frame(width: 24)
                    Text(gadget.title).font(.system(size: 13.5, weight: .bold)).foregroundColor(Ink.sand)
                }
                Text(gadget.line).font(.system(size: 11.5)).foregroundColor(Ink.muted).lineLimit(2).frame(height: 29, alignment: .topLeading)
                HStack(spacing: 6) {
                    ForEach(GadgetSize.allCases) { size in
                        Button(size.title) { add(gadget, size) }.buttonStyle(SoftButton(color: model.hot))
                    }
                }
            }
        }
    }

    private func add(_ gadget: Gadget, _ size: GadgetSize) {
        let screen = NSScreen.screens.first?.frame.size ?? CGSize(width: 1440, height: 900)
        let spot = model.config.parts.widgets.freeSpot(size, width: Double(screen.width), height: Double(screen.height))
        model.config.parts.widgets.items.append(PlacedGadget(gadget, size, x: spot.x, y: spot.y))
        model.message = "\(gadget.title) is on your desktop."
    }
}

/// The few things that some widgets have to know.
struct WidgetChoices: View {
    @EnvironmentObject var model: SettingsModel
    @State private var name = ""
    @State private var day = Date()

    var body: some View {
        let choices = $model.config.parts.gadgets
        VStack(alignment: .leading, spacing: 8) {
            GroupTitle("What Widgets Know")
            Plate {
                VStack(alignment: .leading, spacing: 8) {
                    SwitchRow(title: "24 Hour Clock", line: "Off shows AM and PM.", on: choices.twentyFourHours)
                    ValueRow(title: "Timer", value: number(choices.timerMinutes), range: 1...120) { "\(Int($0)) min" }
                    ValueRow(title: "Focus", value: number(choices.focusMinutes), range: 5...90) { "\(Int($0)) min" }
                    ValueRow(title: "Rest", value: number(choices.restMinutes), range: 1...30) { "\(Int($0)) min" }
                    HStack(spacing: 12) {
                        Text("Skip In Music").font(.system(size: 13)).foregroundColor(Ink.sand).frame(width: 150, alignment: .leading)
                        Picker("Skip In Music", selection: choices.skipSeconds) { ForEach([5, 10, 15, 30], id: \.self) { Text("\($0) sec").tag($0) } }
                            .labelsHidden().pickerStyle(.segmented)
                    }
                    field("Place For Daylight", choices.city)
                    HStack(spacing: 10) {
                        Text("Latitude, Longitude").font(.system(size: 13)).foregroundColor(Ink.sand).frame(width: 150, alignment: .leading)
                        TextField("Latitude", value: choices.latitude, format: .number).textFieldStyle(.roundedBorder).frame(width: 90)
                        TextField("Longitude", value: choices.longitude, format: .number).textFieldStyle(.roundedBorder).frame(width: 90)
                    }
                    field("Server For Ping", choices.pingHost)
                    field("Claude Chats Run On", choices.aiHost, hint: GB.updateHost.contains("@") ? "Your server. Or type user@computer" : "This Mac. Or type user@computer")
                    folder("Photo Frame", model.config.parts.gadgets.photoFolder) { choices.wrappedValue.photoFolder = $0 }
                    folder("Git Projects", model.config.parts.gadgets.gitFolders.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")) {
                        if !choices.wrappedValue.gitFolders.contains($0) { choices.wrappedValue.gitFolders.append($0) }
                    }
                    Divider()
                    ForEach(choices.countdowns) { mark in
                        HStack {
                            Text(mark.wrappedValue.name).foregroundColor(Ink.sand)
                            Text(mark.wrappedValue.day).foregroundColor(Ink.muted)
                            Spacer()
                            Button { model.config.parts.gadgets.countdowns.removeAll { $0.id == mark.wrappedValue.id } } label: { Image(systemName: "xmark") }
                                .buttonStyle(.plain).foregroundColor(Ink.muted).accessibilityLabel("Remove")
                        }
                        .font(.system(size: 13))
                    }
                    HStack(spacing: 10) {
                        TextField("Countdown To", text: $name).textFieldStyle(.roundedBorder)
                        DatePicker("Day", selection: $day, displayedComponents: .date).labelsHidden()
                        Button("Add") {
                            let form = DateFormatter()
                            form.locale = Locale(identifier: "en_US_POSIX")
                            form.dateFormat = "yyyy-MM-dd"
                            model.config.parts.gadgets.countdowns.append(DateMark(name: name, day: form.string(from: day)))
                            name = ""
                        }
                        .buttonStyle(SoftButton(color: model.hot)).disabled(name.isEmpty)
                    }
                }
            }
            AppList(title: "Favorites Widget", empty: "No apps yet.", apps: choices.favorites, ordered: true)
        }
    }

    private func number(_ value: Binding<Int>) -> Binding<Double> {
        Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0.rounded()) })
    }

    private func field(_ title: String, _ text: Binding<String>, hint: String? = nil) -> some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 13)).foregroundColor(Ink.sand).frame(width: 150, alignment: .leading)
            TextField(hint ?? title, text: text).textFieldStyle(.roundedBorder)
        }
    }

    private func folder(_ title: String, _ now: String, _ take: @escaping (String) -> Void) -> some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 13)).foregroundColor(Ink.sand).frame(width: 150, alignment: .leading)
            Text(now.isEmpty ? "No Folder Yet" : now).font(.system(size: 12)).foregroundColor(Ink.muted).lineLimit(1).truncationMode(.middle)
            Spacer()
            Button("Choose Folder…") {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                if panel.runModal() == .OK, let url = panel.url { take(url.path) }
            }
            .buttonStyle(SoftButton(color: model.hot))
        }
    }
}

struct MenuBarPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        let bar = $model.config.parts.menuBar
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    ChoiceRow(title: "Shows", items: MenuStyle.allCases, name: { $0.title }, choice: bar.style)
                    SwitchRow(title: "Symbols", line: "A small symbol in front of every figure.", on: bar.symbols)
                }
            }
            GadgetEditor(title: "In Your Menu Bar", items: bar.items, fits: { $0.inMenuBar })
            Text("Is your menu bar full? macOS hides what does not fit, so start with two or three.").font(.system(size: 11.5)).foregroundColor(Ink.muted)
        }
    }
}

struct WindowsPage: View {
    @EnvironmentObject var model: SettingsModel
    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 10)]

    var body: some View {
        let windows = $model.config.parts.windows
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    ValueRow(title: "Space Between", value: windows.gap, range: 0...32, show: points)
                    SwitchRow(title: "Shortcuts", line: "All the places below.", on: windows.keys)
                    SwitchRow(title: "Drag To An Edge", line: "The sides are halves, corners are quarters, the top fills, the bottom gives thirds.", on: windows.drag)
                    SwitchRow(title: "Preview", line: "Shows on glass where the window will land.", on: windows.preview)
                    SwitchRow(title: "Glide", line: "Windows slide into place. Off means they jump.", on: windows.glide)
                    SwitchRow(title: "Press Again For More Sizes", line: "A half becomes two thirds, then one third.", on: windows.cycle)
                    SwitchRow(title: "Move From Anywhere", line: "Hold ⌃⌥ and drag a window by any spot. Use the right button to resize it.", on: windows.anywhere)
                    SwitchRow(title: "Grid", line: "⌃⌥Space opens a field of dots. Drag over it for any size.", on: windows.grid)
                    SwitchRow(title: "Side Strip", line: "⌃⌥B puts this window on the right and the one behind it next to it.", on: windows.strip)
                    SwitchRow(title: "Desks", line: "⌃⌥⇧1 to 4 saves where your windows are, ⌃⌥1 to 4 puts them back.", on: windows.desks)
                }
            }
            Text("macOS 15 can also tile windows by dragging. Switch that off under System Settings > Desktop & Dock if you see two previews.")
                .font(.system(size: 11.5)).foregroundColor(Ink.muted)
            HStack {
                GroupTitle("Places")
                Spacer()
                if !model.config.parts.windows.shortcuts.isEmpty {
                    Button("Standard Shortcuts") { model.config.parts.windows.shortcuts = [:] }.buttonStyle(SoftButton(color: model.hot))
                }
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(WindowPlace.allCases) { place in row(place) }
            }
        }
    }

    private func row(_ place: WindowPlace) -> some View {
        let keys = Binding(
            get: { model.config.parts.windows.shortcut(place) },
            set: { new in
                // One shortcut can only do one thing: the newest choice wins.
                for other in WindowPlace.allCases where other != place && !new.isEmpty && model.config.parts.windows.shortcut(other) == new {
                    model.config.parts.windows.shortcuts[other.rawValue] = ""
                }
                model.config.parts.windows.shortcuts[place.rawValue] = new == place.standardKey ? nil : new
            })
        return Plate(padding: 10) {
            HStack(spacing: 10) {
                PlacePicture(place: place).frame(width: 38, height: 26)
                Text(place.title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Ink.sand).lineLimit(1)
                Spacer(minLength: 4)
                KeyRecorder(value: keys).frame(width: 128)
                Button { keys.wrappedValue = "" } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)) }
                    .buttonStyle(.plain).foregroundColor(Ink.muted).accessibilityLabel("No Shortcut").disabled(keys.wrappedValue.isEmpty)
            }
        }
    }
}

/// A tiny screen with the place of the window in it.
struct PlacePicture: View {
    @EnvironmentObject var model: SettingsModel
    let place: WindowPlace

    var body: some View {
        GeometryReader { box in
            let w = box.size.width, h = box.size.height
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 5).strokeBorder(Ink.muted.opacity(0.7), lineWidth: 1)
                if let unit = place.unit {
                    RoundedRectangle(cornerRadius: 3).fill(model.hot)
                        .frame(width: max(2, CGFloat(unit.w) * (w - 6) - 1), height: max(2, CGFloat(unit.h) * (h - 6) - 1))
                        .offset(x: 3 + CGFloat(unit.x) * (w - 6), y: 3 + CGFloat(unit.y) * (h - 6))
                } else {
                    Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundColor(model.hot).frame(width: w, height: h)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var symbol: String {
        switch place {
        case .tall: return "arrow.up.and.down"
        case .wide: return "arrow.left.and.right"
        case .larger: return "plus"
        case .smaller: return "minus"
        case .restore: return "arrow.uturn.backward"
        case .nextDisplay: return "arrow.right.to.line"
        case .previousDisplay: return "arrow.left.to.line"
        default: return "scope"
        }
    }
}

struct ClipboardPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        let clips = $model.config.parts.clipboard
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    ShortcutRow(title: "Shortcut", line: "Opens everything you copied, above any app.", keys: clips.shortcut)
                    SwitchRow(title: "Tap Left ⌘ Twice", line: "Opens it as well.", on: clips.doubleTap)
                    SwitchRow(title: "Paste At Once", line: "Off only puts your choice on the clipboard.", on: clips.pasteAtOnce)
                    SwitchRow(title: "Pictures", line: "Also keeps pictures you copy.", on: clips.pictures)
                }
            }
            GroupTitle("Private")
            Plate {
                VStack(spacing: 4) {
                    SwitchRow(title: "Skip Passwords", line: "Never keeps what a password manager marks as secret.", on: clips.skipPasswords)
                    SwitchRow(title: "Forget Login Codes", line: "Short codes of digits are gone after 10 minutes.", on: clips.forgetCodes)
                    ValueRow(title: "Keep At Most", value: number(clips.keep), range: 50...2000) { "\(Int($0))" }
                    ValueRow(title: "Forget After", value: number(clips.days), range: 0...180) { $0 < 1 ? "Never" : "\(Int($0)) days" }
                    Text("Your history is locked with a key in the Keychain of this Mac, and never leaves it.")
                        .font(.system(size: 11.5)).foregroundColor(Ink.muted).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            AppList(title: "Apps It Never Listens To", empty: "No apps yet.", apps: clips.quietApps)
        }
    }

    private func number(_ value: Binding<Int>) -> Binding<Double> {
        Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0.rounded()) })
    }
}

struct FilesPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        let files = $model.config.parts.files
        VStack(alignment: .leading, spacing: 18) {
            Plate {
                VStack(spacing: 4) {
                    ShortcutRow(title: "Shortcut", line: "Opens the file browser from any app.", keys: files.shortcut)
                    SwitchRow(title: "Two Panes", line: "Two folders next to each other.", on: files.twoPanes)
                    SwitchRow(title: "Folder Sizes", line: "Counts what is really inside every folder.", on: files.sizes)
                    SwitchRow(title: "Hidden Files", line: "Also shows files that macOS hides.", on: files.hidden)
                    SwitchRow(title: "Git Marks", line: "Shows which files changed in a project.", on: files.gitMarks)
                    SwitchRow(title: "Preview", line: "Shows the file you select on the right.", on: files.preview)
                }
            }
            Button("Open Files") { model.openFiles() }.buttonStyle(SoftButton(color: model.hot, strong: true))
        }
    }
}

struct CargoPage: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        let cargo = $model.config.parts.cargo
        VStack(alignment: .leading, spacing: 18) {
            Button("Open Cargo") { model.openCargo() }.buttonStyle(SoftButton(color: model.hot, strong: true))
            Plate {
                VStack(spacing: 4) {
                    ShortcutRow(title: "Shortcut", line: "Opens Cargo from any app.", keys: cargo.shortcut)
                    SwitchRow(title: "Own App", line: "Also shows Gimbal Cargo in Applications.", on: cargo.ownApp)
                    SwitchRow(title: "Hidden Files", line: "Also shows files that macOS hides.", on: cargo.hidden)
                    SwitchRow(title: "Ask My Server", line: "Also lists what Claude made on the computer where your chats run.", on: cargo.server)
                }
            }
            Plate {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Glide Speed").font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand)
                        Spacer()
                        Text("\(Int(model.config.parts.cargo.speed.rounded())) rows a second").font(.system(size: 12)).foregroundColor(Ink.muted)
                    }
                    Slider(value: Binding(get: { log(max(1, model.config.parts.cargo.speed)) }, set: { model.config.parts.cargo.speed = exp($0).rounded() }), in: 0...log(80)).tint(model.hot)
                        .accessibilityLabel("Glide Speed")
                    Text("Hold ⌘ and press on a row, or hold ⌘↓. The choice goes on slowly by itself until you let go. ⌘+ and ⌘− change the speed while it runs.")
                        .font(.system(size: 11.5)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
