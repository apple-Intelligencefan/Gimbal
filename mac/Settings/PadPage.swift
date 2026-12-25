import SwiftUI

struct PadPage: View {
    @EnvironmentObject var model: SettingsModel
    @StateObject private var live = LiveFingers()

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                PageTitle(title: "Pad", line: "Click a part of the trackpad to choose what it does.")
                Spacer()
                Toggle("Show My Finger", isOn: $live.on).toggleStyle(.switch).tint(model.hot).controlSize(.small)
                    .foregroundColor(Ink.muted).font(.system(size: 12))
            }
            LayoutBar()
            HStack(alignment: .top, spacing: 16) {
                PadPicture(fingers: live.fingers).frame(width: 440, height: 275)
                Inspector()
            }
            LayoutFooter()
        }
        .onDisappear { live.on = false }
    }
}

/// Reads the real trackpad while the switch is on, so you can see where the edges are.
final class LiveFingers: ObservableObject {
    @Published var fingers: [Pt] = []
    @Published var on = false {
        didSet { on ? start() : stop() }
    }

    private func start() {
        TouchReader.shared.onFrame = { [weak self] list in
            self?.fingers = list.map { Pt(x: $0.x, y: $0.y) }
        }
        TouchReader.shared.start()
    }

    private func stop() {
        TouchReader.shared.onFrame = nil
        TouchReader.shared.stopNow()
        fingers = []
    }

    deinit { if on { TouchReader.shared.stopNow() } }
}

/// The row of layouts: one for everywhere, and one for each app that has its own.
struct LayoutBar: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(model.config.layouts) { layout in chip(layout) }
                }
                .padding(.vertical, 2)
            }
            AppMenu(title: "Add App") { model.addLayout(forApp: $0) }
        }
    }

    private func chip(_ layout: PadLayout) -> some View {
        let chosen = layout.id == model.layoutID
        return Button {
            model.layoutID = layout.id
            model.part = .left
        } label: {
            Group {
                if let app = layout.apps.first {
                    AppChip(id: app)
                } else {
                    Label("Everywhere", systemImage: "globe.europe.africa")
                }
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundColor(chosen ? Ink.sand : Ink.muted)
            .opacity(layout.on ? 1 : 0.45)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Capsule(style: .circular).fill(chosen ? Ink.raised : Ink.panel))
            .overlay(Capsule(style: .circular).strokeBorder(chosen ? model.hot : model.warm.opacity(0.2), lineWidth: chosen ? 1.5 : 1))
            .contentShape(Capsule(style: .circular))
        }
        .buttonStyle(.plain)
    }
}

/// The trackpad itself. Every zone is a button.
struct PadPicture: View {
    @EnvironmentObject var model: SettingsModel
    let fingers: [Pt]

    private var edge: CGFloat { CGFloat(model.config.feel.edge) }
    private var row: CGFloat { CGFloat(model.config.feel.row) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let side = max(46, w * edge), top = max(50, h * row)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Ink.panel)
                DotField(color: model.hot, fingers: fingers).padding(8)
                // Next to each other and never shifted on top of each other: a click on Brightness may not land on Volume.
                VStack(spacing: 0) {
                    buttonRow(width: w, height: top)
                    HStack(spacing: 0) {
                        rail(.left, model.layout.left, model.config.switches.leftSlider).frame(width: side, height: h - top)
                        VStack(spacing: 0) {
                            middle(width: w - side * 2, height: h - top * 2)
                            rail(.bottom, model.layout.bottom, model.config.switches.bottomSlider).frame(width: w - side * 2, height: top)
                        }
                        rail(.right, model.layout.right, model.config.switches.rightSlider).frame(width: side, height: h - top)
                    }
                }
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(model.warm.opacity(0.45), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func zone(_ part: PadPart, on: Bool) -> some View {
        let chosen = model.part == part
        return RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(chosen ? model.hot.opacity(0.22) : Ink.raised.opacity(0.75))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(chosen ? model.hot : model.warm.opacity(on ? 0.35 : 0.12),
                                  lineWidth: chosen ? 1.5 : 1))
    }

    private func rail(_ part: PadPart, _ slot: SliderSlot, _ on: Bool) -> some View {
        let live = on && slot.kind != .off
        return Button { model.part = part } label: {
            ZStack {
                zone(part, on: live)
                if part == .bottom {
                    HStack(spacing: 7) {
                        Image(systemName: slot.kind.symbol)
                        Text(slot.kind.title).font(.system(size: 11, weight: .semibold)).lineLimit(1)
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: slot.kind.symbol)
                        ForEach(0..<7, id: \.self) { i in
                            Circle().fill(live ? model.warm.opacity(0.25 + Double(6 - i) * 0.12) : Ink.dot)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(live ? Ink.sand : Ink.muted.opacity(0.6))
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(slot.kind.title)
        .accessibilityLabel("\(name(part)): \(slot.kind.title)")
    }

    private func name(_ part: PadPart) -> String {
        switch part {
        case .left: return "Left Edge"
        case .right: return "Right Edge"
        case .bottom: return "Bottom Edge"
        default: return "Middle"
        }
    }

    private func buttonRow(width: CGFloat, height: CGFloat) -> some View {
        let buttons = model.layout.buttons
        let total = CGFloat(max(0.001, buttons.reduce(0) { $0 + $1.weight }))
        return HStack(spacing: 0) {
            ForEach(buttons) { button in
                tile(button).frame(width: width * CGFloat(button.weight) / total, height: height)
            }
            if buttons.isEmpty {
                Button("Add A Button") { model.addButton() }
                    .buttonStyle(SoftButton(color: model.hot))
                    .frame(width: width, height: height)
            }
        }
        .opacity(model.config.switches.buttons ? 1 : 0.35)
    }

    private func tile(_ button: PadButton) -> some View {
        Button { model.part = .button(button.id) } label: {
            ZStack {
                zone(.button(button.id), on: true)
                VStack(spacing: 4) {
                    Image(systemName: button.tap.kind.symbol).font(.system(size: 14, weight: .semibold))
                    Text(button.tap.title).font(.system(size: 9.5, weight: .semibold)).lineLimit(1)
                        .foregroundColor(Ink.muted)
                }
                .foregroundColor(Ink.sand)
                .padding(.horizontal, 5)
            }
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(button.tap.title)
        .accessibilityLabel("Button: \(button.tap.title)")
    }

    private func middle(width: CGFloat, height: CGFloat) -> some View {
        let shapes = model.layout.shapes.filter { $0.on }
        let chosen = model.part == .middle
        return Button { model.part = .middle } label: {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(shapes.prefix(5)) { shape in
                        ShapePicture(points: shape.samples.first ?? [], color: model.warm, line: 2)
                            .frame(width: 30, height: 30)
                    }
                }
                Text(shapes.isEmpty ? "Draw Pad" : "\(shapes.count) Shapes")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(chosen ? model.hot : Ink.muted)
            }
            .frame(width: width, height: height)
            .opacity(model.config.switches.shapes ? 1 : 0.35)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension SettingsModel {
    func addButton() {
        guard layout.buttons.count < 8 else { return }
        let new = PadButton(PadAction(.playPause))
        layout.buttons.append(new)
        part = .button(new.id)
    }

    func moveButton(_ id: String, by step: Int) {
        guard let from = layout.buttons.firstIndex(where: { $0.id == id }) else { return }
        let to = from + step
        guard layout.buttons.indices.contains(to) else { return }
        layout.buttons.swapAt(from, to)
    }

    func removeButton(_ id: String) {
        part = .middle
        layout.buttons.removeAll { $0.id == id }
    }

    func button(_ id: String) -> Binding<PadButton> {
        Binding(
            get: { self.layout.buttons.first { $0.id == id } ?? PadButton(PadAction()) },
            set: { new in
                guard let i = self.layout.buttons.firstIndex(where: { $0.id == id }) else { return }
                self.layout.buttons[i] = new
            })
    }
}

/// The settings of the part that was clicked.
struct Inspector: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        Plate {
            VStack(alignment: .leading, spacing: 12) {
                switch model.part {
                case .left:
                    SliderEditor(title: "Left Edge", slot: $model.layout.left, on: $model.config.switches.leftSlider).id("Left")
                case .right:
                    SliderEditor(title: "Right Edge", slot: $model.layout.right, on: $model.config.switches.rightSlider).id("Right")
                case .bottom:
                    SliderEditor(title: "Bottom Edge", slot: $model.layout.bottom, on: $model.config.switches.bottomSlider).id("Bottom")
                case .middle:
                    MiddleEditor()
                case .button(let id):
                    ButtonEditor(id: id, button: model.button(id))
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 243, alignment: .top)
        }
    }
}

struct FieldLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.system(size: 11.5, weight: .semibold)).foregroundColor(Ink.muted) }
}

struct SliderEditor: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    @Binding var slot: SliderSlot
    @Binding var on: Bool

    var body: some View {
        HStack {
            Text(title).font(.system(size: 15, weight: .bold)).foregroundColor(Ink.sand)
            Spacer()
            Toggle(title, isOn: $on).labelsHidden().toggleStyle(.switch).tint(model.hot).controlSize(.small)
        }
        FieldLabel("What It Does")
        Picker("What It Does", selection: $slot.kind) {
            ForEach(SliderKind.allCases) { kind in
                Label(kind.title, systemImage: kind.symbol).tag(kind)
            }
        }
        .labelsHidden()
        if slot.kind == .custom {
            FieldLabel(title == "Bottom Edge" ? "Slide Right" : "Slide Up")
            ActionField(action: $slot.up)
            FieldLabel(title == "Bottom Edge" ? "Slide Left" : "Slide Down")
            ActionField(action: $slot.down)
        }
        if slot.kind != .off {
            HStack {
                FieldLabel("Speed")
                Slider(value: $slot.speed, in: 0.3...3).tint(model.hot).accessibilityLabel("Speed")
                Text(String(format: "%.1f×", slot.speed)).font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundColor(model.hot)
            }
            Toggle("Turn The Direction Around", isOn: $slot.inverted).font(.system(size: 12))
                .foregroundColor(Ink.sand)
        }
    }
}

struct ButtonEditor: View {
    @EnvironmentObject var model: SettingsModel
    let id: String
    @Binding var button: PadButton

    var body: some View {
        HStack(spacing: 6) {
            Text("Button").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.sand)
            Spacer()
            small("chevron.left", "Move Left") { model.moveButton(id, by: -1) }
            small("chevron.right", "Move Right") { model.moveButton(id, by: 1) }
            small("trash", "Remove Button") { model.removeButton(id) }
        }
        FieldLabel("Tap")
        ActionField(action: $button.tap)
        FieldLabel("Rest Your Finger On It")
        ActionField(action: $button.hold)
        HStack {
            FieldLabel("Width")
            Slider(value: $button.weight, in: 0.5...3).tint(model.hot).accessibilityLabel("Width")
        }
        Button("Add Another Button") { model.addButton() }
            .buttonStyle(SoftButton(color: model.hot))
            .disabled(model.layout.buttons.count >= 8)
    }

    private func small(_ symbol: String, _ help: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundColor(Ink.sand)
                .frame(width: 26, height: 24)
                .background(RoundedRectangle(cornerRadius: 7).fill(Ink.raised))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

struct MiddleEditor: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        Text("Middle").font(.system(size: 15, weight: .bold)).foregroundColor(Ink.sand)
        Text("Draw a shape here with one finger to run its action. A tap without moving is still a normal click.")
            .font(.system(size: 12)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
        Button("Edit Shapes") { model.page = .shapes }.buttonStyle(SoftButton(color: model.hot, strong: true))
        if model.layoutID != PadLayout.everywhereID {
            Toggle("Also Use The Shapes From Everywhere", isOn: $model.layout.useSharedShapes)
                .font(.system(size: 12)).foregroundColor(Ink.sand)
        }
        FieldLabel("Two Finger Tap")
        ActionField(action: $model.layout.twoFingerTap)
        if !model.config.switches.twoFingerTap {
            Button("Turn On Two Finger Tap") { model.config.switches.twoFingerTap = true }
                .buttonStyle(SoftButton(color: model.hot))
        }
    }
}

struct LayoutFooter: View {
    @EnvironmentObject var model: SettingsModel
    @State private var asking = false

    var body: some View {
        HStack(spacing: 10) {
            if model.layoutID != PadLayout.everywhereID {
                Toggle("Use This Layout", isOn: $model.layout.on).toggleStyle(.switch).tint(model.hot)
                    .controlSize(.small).foregroundColor(Ink.sand).font(.system(size: 12))
                Button("Remove Layout") { asking = true }.buttonStyle(SoftButton(color: model.hot))
                    .confirmationDialog("Remove the layout for \(model.layout.name)?", isPresented: $asking) {
                        Button("Remove Layout", role: .destructive) { model.removeLayout() }
                    }
            }
            Spacer()
            Button("Save As File…") { model.exportLayout() }.buttonStyle(SoftButton(color: model.hot))
            Button("Open File…") { model.importFile() }.buttonStyle(SoftButton(color: model.hot))
        }
    }
}
