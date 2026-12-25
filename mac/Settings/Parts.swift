import AppKit
import SwiftUI

/// A dark box with a thin copper edge.
struct Plate<Content: View>: View {
    @EnvironmentObject var model: SettingsModel
    let inset: CGFloat
    let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.inset = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(round: 18, inside: true)
    }
}

struct PageTitle: View {
    let title: String
    let line: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 24, weight: .bold)).foregroundColor(Ink.sand)
            Text(line).font(.system(size: 13)).foregroundColor(Ink.muted)
        }
    }
}

struct SoftButton: ButtonStyle {
    let color: Color
    var strong = false
    @Environment(\.isEnabled) private var enabled
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundColor(strong && enabled ? Ink.back : Ink.sand)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule(style: .circular).fill(strong && enabled ? color : Ink.raised))
            .overlay(Capsule(style: .circular).fill(Color.white.opacity(over && enabled ? 0.12 : 0)))
            .overlay(Capsule(style: .circular).strokeBorder(color.opacity(strong && enabled ? 0 : over ? 0.8 : 0.35), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .opacity(enabled ? 1 : 0.55)
            .animation(Theme.shared.bouncy, value: configuration.isPressed)
            .animation(Theme.shared.quick, value: over)
            .onHover { over = $0 }
            .onChange(of: configuration.isPressed) { down in if down { Haptic.tap() } }
            .contentShape(Capsule(style: .circular))
    }
}

/// One feature with its own switch.
struct SwitchRow: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    let line: String
    @Binding var on: Bool

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand)
                Text(line).font(.system(size: 11.5)).foregroundColor(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle(title, isOn: $on).labelsHidden().toggleStyle(.switch).tint(model.hot)
        }
        .padding(.vertical, 5)
        .ticks(on)
    }
}

/// A slider with its name and a readable value.
struct ValueRow: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let show: (Double) -> String

    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 13)).foregroundColor(Ink.sand).frame(width: 150, alignment: .leading)
            Slider(value: $value, in: range).tint(model.hot).accessibilityLabel(title)
            Text(show(value)).font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundColor(model.hot).frame(width: 64, alignment: .trailing)
        }
        .padding(.vertical, 3)
        // You feel it when you are at the end.
        .ticks(value <= range.lowerBound || value >= range.upperBound, .line)
    }
}

struct ChoiceRow<Item: Identifiable & Hashable>: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    let items: [Item]
    let name: (Item) -> String
    @Binding var choice: Item

    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 13)).foregroundColor(Ink.sand).frame(width: 150, alignment: .leading)
            Picker(title, selection: $choice) {
                ForEach(items) { item in Text(name(item)).tag(item) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
        }
        .padding(.vertical, 3)
        .ticks(choice)
    }
}

/// The field of dots behind the pad. Dots near a finger light up.
struct DotField: View {
    let color: Color
    var gap: CGFloat = 15
    var fingers: [Pt] = []

    var body: some View {
        Canvas { context, size in
            let columns = max(1, Int(size.width / gap)), rows = max(1, Int(size.height / gap))
            let dx = size.width / CGFloat(columns), dy = size.height / CGFloat(rows)
            // The calm dots are one drawing together.
            var calm = Path()
            for r in 0..<rows {
                for c in 0..<columns {
                    let p = CGPoint(x: (CGFloat(c) + 0.5) * dx, y: (CGFloat(r) + 0.5) * dy)
                    var glow = 0.0
                    for f in fingers {
                        let far = hypot(p.x - CGFloat(f.x) * size.width, p.y - CGFloat(1 - f.y) * size.height)
                        glow = max(glow, 1 - Double(far) / 58)
                    }
                    let d: CGFloat = 2.2 + 2.6 * CGFloat(glow)
                    let box = CGRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)
                    if glow > 0 { context.fill(Path(ellipseIn: box), with: .color(color.opacity(0.35 + 0.65 * glow))) } else { calm.addEllipse(in: box) }
                }
            }
            context.fill(calm, with: .color(Ink.dot.opacity(0.7)))
        }
        .accessibilityHidden(true)
    }
}

/// A small drawing of a shape, with a dot where it starts.
struct ShapePicture: View {
    let points: [Pt]
    let color: Color
    var line: CGFloat = 3

    var body: some View {
        Canvas { context, size in
            guard points.count > 1 else { return }
            let xs = points.map { $0.x }, ys = points.map { $0.y }
            let minX = xs.min() ?? 0, maxX = xs.max() ?? 1, minY = ys.min() ?? 0, maxY = ys.max() ?? 1
            let extent = max(max(maxX - minX, maxY - minY), 0.0001)
            let room = Double(min(size.width, size.height)) - Double(line) * 2 - 6
            func place(_ p: Pt) -> CGPoint {
                let x = (p.x - (minX + maxX) / 2) / extent * room
                let y = (p.y - (minY + maxY) / 2) / extent * room
                return CGPoint(x: size.width / 2 + CGFloat(x), y: size.height / 2 - CGFloat(y))
            }
            var path = Path()
            path.move(to: place(points[0]))
            for p in points.dropFirst() { path.addLine(to: place(p)) }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
            let s = place(points[0])
            let d = line * 2.4
            context.fill(Path(ellipseIn: CGRect(x: s.x - d / 2, y: s.y - d / 2, width: d, height: d)), with: .color(Ink.sand))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Choosing an action

struct ActionField: View {
    @EnvironmentObject var model: SettingsModel
    @Binding var action: PadAction
    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: action.kind.symbol).foregroundColor(model.hot).frame(width: 18)
                Text(action.title).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .bold))
                    .foregroundColor(Ink.muted)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(Ink.sand)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Ink.raised))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(model.warm.opacity(0.3)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            ActionPicker(action: $action, open: $open).environmentObject(model)
        }
    }
}

struct ActionPicker: View {
    @EnvironmentObject var model: SettingsModel
    @Binding var action: PadAction
    @Binding var open: Bool
    @State private var search = ""

    private func kinds(_ group: ActionGroup) -> [ActionKind] {
        ActionKind.allCases.filter { kind in
            kind.group == group && (search.isEmpty || kind.title.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search Actions", text: $search).textFieldStyle(.roundedBorder).padding(12)
            if action.kind.needsValue {
                ValueEditor(action: $action, open: $open).padding(.horizontal, 12).padding(.bottom, 12)
            } else if action.kind.isPlayer {
                HStack {
                    Text("Which App").font(.system(size: 12)).foregroundColor(Ink.muted)
                    Spacer()
                    Picker("Which App", selection: $action.value) {
                        Text("Same As The Trackpad").tag("")
                        ForEach(PlayerChoice.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    .labelsHidden().fixedSize()
                }
                .padding(.horizontal, 12).padding(.bottom, 12)
            }
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(ActionGroup.allCases, id: \.self) { group in
                        section(group)
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 310, height: 420)
        .background(Ink.panel)
        .dressed(.settings)
    }

    @ViewBuilder private func section(_ group: ActionGroup) -> some View {
        let list = kinds(group)
        if !list.isEmpty {
            Text(group.rawValue).font(.system(size: 11, weight: .bold)).foregroundColor(Ink.muted)
                .padding(.horizontal, 8).padding(.top, 8)
            ForEach(list) { kind in row(kind) }
        }
    }

    private func row(_ kind: ActionKind) -> some View {
        let chosen = action.kind == kind
        return Button {
            if action.kind != kind { action = PadAction(kind) }
            if !kind.needsValue && !kind.isPlayer { open = false }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: kind.symbol).frame(width: 20).foregroundColor(chosen ? Ink.back : model.hot)
                Text(kind.title)
                Spacer()
            }
            .font(.system(size: 13))
            .foregroundColor(chosen ? Ink.back : Ink.sand)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 7).fill(chosen ? model.hot : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The extra field for actions of your own: a shortcut, something to open, text, or an Apple Shortcut.
struct ValueEditor: View {
    @EnvironmentObject var model: SettingsModel
    @Binding var action: PadAction
    @Binding var open: Bool
    @State private var shortcuts: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch action.kind {
            case .keystroke:
                KeyRecorder(value: $action.value)
            case .open:
                HStack {
                    TextField("App, File Or https:// Link", text: $action.value).textFieldStyle(.roundedBorder)
                    Button("Choose…", action: choose)
                }
            case .typeText:
                TextField("Text To Type", text: $action.value).textFieldStyle(.roundedBorder)
            case .shortcut:
                Picker("Shortcut", selection: $action.value) {
                    Text("Choose One").tag("")
                    if !action.value.isEmpty && !shortcuts.contains(action.value) {
                        Text(action.value).tag(action.value)
                    }
                    ForEach(shortcuts, id: \.self) { name in Text(name).tag(name) }
                }
                .labelsHidden()
                .onAppear(perform: loadShortcuts)
            default:
                EmptyView()
            }
            HStack {
                TextField("Name On The Pad (Optional)", text: $action.label).textFieldStyle(.roundedBorder)
                Button("Done") { open = false }.keyboardShortcut(.defaultAction)
            }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url { action.value = url.path }
    }

    private func loadShortcuts() {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["list"]
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let names = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
            DispatchQueue.main.async { shortcuts = names }
        }
    }
}

struct KeyRecorder: View {
    @EnvironmentObject var model: SettingsModel
    @Binding var value: String
    @State private var monitor: Any?

    private var label: String {
        if monitor != nil { return "Press The Keys Now" }
        return KeyCombo(value)?.pretty ?? "Click To Record"
    }

    var body: some View {
        Button { monitor == nil ? start() : stop() } label: {
            HStack {
                Image(systemName: monitor == nil ? "keyboard" : "record.circle").foregroundColor(model.hot)
                Text(label).font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            .foregroundColor(Ink.sand)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 8).fill(Ink.raised))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .strokeBorder(model.hot.opacity(monitor == nil ? 0.25 : 1), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onDisappear(perform: stop)
    }

    private func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let m = event.modifierFlags
            if let text = KeyCombo.text(
                code: event.keyCode, control: m.contains(.control), option: m.contains(.option),
                shift: m.contains(.shift), command: m.contains(.command)) {
                value = text
                stop()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

struct AppChip: View {
    let id: String

    var body: some View {
        HStack(spacing: 6) {
            if let icon = AppInfo.icon(id) {
                Image(nsImage: icon).resizable().frame(width: 18, height: 18)
            } else {
                Image(systemName: "app.dashed").frame(width: 18, height: 18)
            }
            Text(AppInfo.name(id)).lineLimit(1)
        }
    }
}

/// Lists the open apps, with a way to pick any other app.
struct AppMenu: View {
    let title: String
    let pick: (String) -> Void

    var body: some View {
        Menu(title) {
            ForEach(AppInfo.running()) { app in
                Button(app.name) { pick(app.id) }
            }
            Divider()
            Button("Another App…") { if let id = AppInfo.choose() { pick(id) } }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}
