import AppKit
import SwiftUI

struct ShapesPage: View {
    @EnvironmentObject var model: SettingsModel
    @State private var teaching: Lesson?
    @State private var library = false

    private let columns = [GridItem(.adaptive(minimum: 270), spacing: 14)]

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                PageTitle(title: "Shapes", line: "Draw one in the middle of the pad. The bright dot is where you start.")
                Spacer()
                Button("Ready-Made Drawings") { library = true }.buttonStyle(SoftButton(color: model.hot))
                Button("Teach A New Shape") { teaching = Lesson(id: nil) }
                    .buttonStyle(SoftButton(color: model.hot, strong: true))
            }
            LayoutBar()
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach($model.layout.shapes) { $shape in
                    ShapeCard(shape: $shape, teach: { teaching = Lesson(id: shape.id) }, remove: { remove(shape.id) })
                }
            }
            if model.layout.shapes.isEmpty {
                Plate {
                    Text("No shapes here yet. Teach one by drawing it three times.")
                        .font(.system(size: 13)).foregroundColor(Ink.muted)
                }
            }
        }
        .sheet(isPresented: $library) { LibrarySheet { library = false }.environmentObject(model) }
        .sheet(item: $teaching) { lesson in
            TeachSheet(lesson: lesson) { teaching = nil }.environmentObject(model)
        }
    }

    private func remove(_ id: String) { model.layout.shapes.removeAll { $0.id == id } }
}

struct ShapeCard: View {
    @EnvironmentObject var model: SettingsModel
    @Binding var shape: PadShape
    let teach: () -> Void
    let remove: () -> Void

    var body: some View {
        Plate(padding: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Ink.back)
                    ShapePicture(points: shape.samples.first ?? [], color: shape.on ? model.hot : Ink.muted)
                        .padding(8)
                }
                .frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("Name", text: $shape.name).textFieldStyle(.plain)
                            .font(.system(size: 13.5, weight: .bold)).foregroundColor(Ink.sand)
                        Toggle(shape.name, isOn: $shape.on).labelsHidden().toggleStyle(.switch).tint(model.hot)
                            .controlSize(.mini)
                    }
                    ActionField(action: $shape.action)
                    HStack(spacing: 12) {
                        Button("Teach Again", action: teach)
                        Button("Remove", action: remove)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Ink.muted)
                }
            }
        }
    }
}

struct Lesson: Identifiable {
    /// The shape that is taught again, or nil for a new one.
    let shapeID: String?
    var id: String { shapeID ?? "new" }
    init(id: String?) { shapeID = id }
}

/// Collects three strokes straight from the trackpad, with the pointer held still.
final class StrokeRecorder: ObservableObject {
    @Published var live: [Pt] = []
    @Published var samples: [[Pt]] = []
    @Published var armed = false
    @Published var hint = ""

    private var finger: Int32 = -1
    private var monitor: Any?

    func begin() {
        guard !armed else { return }
        guard TouchReader.shared.available else {
            hint = "The trackpad cannot be read on this Mac. Draw with the pointer instead."
            return
        }
        if samples.count >= 3 { samples = [] }
        armed = true
        hint = ""
        CGAssociateMouseAndMouseCursorPosition(0)
        TouchReader.shared.onFrame = { [weak self] in self?.frame($0) }
        TouchReader.shared.start()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            // Escape stops. Clicks are ignored, because the finger is busy drawing.
            if event.type == .keyDown && event.keyCode == 53 { self?.end() }
            return nil
        }
    }

    func end() {
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard armed else { return }
        armed = false
        live = []
        finger = -1
        TouchReader.shared.onFrame = nil
        TouchReader.shared.stopNow()
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    private func frame(_ fingers: [Finger]) {
        guard armed else { return }
        if fingers.count > 1 {
            live = []
            finger = -2
            return
        }
        guard let f = fingers.first else {
            if finger >= 0 { finish(live) }
            finger = -1
            live = []
            return
        }
        if finger == -2 { return }
        if f.id != finger {
            finger = f.id
            live = []
        }
        live.append(Pt(x: f.x * TouchReader.shared.aspect, y: f.y))
    }

    func finish(_ stroke: [Pt]) {
        guard Recognizer.length(stroke) > 0.15, Recognizer.prepare(stroke) != nil else {
            hint = "That was very small. Draw it a bit bigger."
            return
        }
        hint = ""
        samples.append(stroke)
        if samples.count >= 3 { end() }
    }

    deinit { if armed { CGAssociateMouseAndMouseCursorPosition(1) } }
}

struct TeachSheet: View {
    @EnvironmentObject var model: SettingsModel
    let lesson: Lesson
    let close: () -> Void
    @StateObject private var recorder = StrokeRecorder()
    @State private var name = ""
    @State private var action = PadAction(.missionControl)

    private let size = CGSize(width: 448, height: 280)
    private var done: Bool { recorder.samples.count >= 3 }

    private var warning: String? {
        guard done else { return nil }
        let ready = recorder.samples.compactMap { Recognizer.prepare($0) }
        if ready.count == 3 {
            let worst = min(Recognizer.score(ready[0], ready[1]), Recognizer.score(ready[1], ready[2]))
            if worst < 0.6 { return "These three look quite different. It works better when they look alike." }
        }
        let others = model.layout.shapes.filter { $0.id != lesson.shapeID }
        if let twin = Recognizer.clash(recorder.samples, with: others) {
            return "This looks a lot like \(twin.name), so neither may work. Try another shape."
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageTitle(title: lesson.shapeID == nil ? "Teach A New Shape" : "Teach It Again",
                      line: "Press Start, then draw the same shape three times with one finger.")
            canvas
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in sample(i) }
                Spacer()
                if done {
                    Button("Start Over") { recorder.samples = [] }.buttonStyle(SoftButton(color: model.hot))
                } else {
                    Button(recorder.armed ? "Drawing…" : "Start") { recorder.begin() }
                        .buttonStyle(SoftButton(color: model.hot, strong: true))
                        .keyboardShortcut(.space, modifiers: [])
                        .disabled(recorder.armed)
                }
            }
            if let text = warning ?? (recorder.hint.isEmpty ? nil : recorder.hint) {
                Label(text, systemImage: "exclamationmark.triangle").font(.system(size: 12)).foregroundColor(model.warm)
            }
            if done {
                HStack(spacing: 10) {
                    TextField("Name", text: $name).textFieldStyle(.roundedBorder).frame(width: 150)
                    ActionField(action: $action)
                }
            }
            HStack {
                Spacer()
                Button("Cancel") { finish(save: false) }.buttonStyle(SoftButton(color: model.hot))
                Button("Save Shape") { finish(save: true) }
                    .buttonStyle(SoftButton(color: model.hot, strong: true)).disabled(!done)
            }
        }
        .padding(22)
        .frame(width: size.width + 44)
        .background(Ink.back)
        .dressed(.settings)
        .onAppear(perform: load)
        .onDisappear { recorder.end() }
    }

    private var canvas: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.panel)
            DotField(color: model.hot, fingers: lastPoint).padding(6)
            Canvas { context, area in
                guard recorder.live.count > 1 else { return }
                var path = Path()
                for (i, p) in recorder.live.enumerated() {
                    let at = CGPoint(x: CGFloat(p.x / TouchReader.shared.aspect) * area.width, y: CGFloat(1 - p.y) * area.height)
                    if i == 0 { path.move(to: at) } else { path.addLine(to: at) }
                }
                context.stroke(path, with: .color(model.hot), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if recorder.live.isEmpty {
                Text(recorder.armed ? "Draw Now. Esc Stops." : (done ? "Got It" : "Press Start Or The Space Bar"))
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(Ink.muted)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Capsule(style: .circular).fill(Ink.back.opacity(0.85)))
            }
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(recorder.armed ? model.hot : model.warm.opacity(0.35), lineWidth: recorder.armed ? 2 : 1)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(pointerDrawing)
    }

    /// Dragging with the pointer also works, for example with a mouse.
    private var pointerDrawing: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { drag in
                guard !recorder.armed, !done else { return }
                let y = Double(1 - drag.location.y / size.height)
                recorder.live.append(Pt(x: Double(drag.location.x / size.height), y: y))
            }
            .onEnded { _ in
                guard !recorder.armed, !done else { return }
                recorder.finish(recorder.live)
                recorder.live = []
            }
    }

    private var lastPoint: [Pt] {
        guard let p = recorder.live.last else { return [] }
        return [Pt(x: p.x / TouchReader.shared.aspect, y: p.y)]
    }

    private func sample(_ i: Int) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9).fill(Ink.panel)
            if recorder.samples.indices.contains(i) {
                ShapePicture(points: recorder.samples[i], color: model.hot, line: 2.5).padding(5)
            } else {
                Text("\(i + 1)").font(.system(size: 14, weight: .bold)).foregroundColor(Ink.dot)
            }
        }
        .frame(width: 52, height: 52)
    }

    private func load() {
        guard let old = model.layout.shapes.first(where: { $0.id == lesson.shapeID }) else { return }
        name = old.name
        action = old.action
    }

    private func finish(save: Bool) {
        recorder.end()
        if save {
            let title = name.trimmingCharacters(in: .whitespaces)
            let samples = recorder.samples.map { Recognizer.resample($0) }
            if let i = model.layout.shapes.firstIndex(where: { $0.id == lesson.shapeID }) {
                model.layout.shapes[i].samples = samples
                model.layout.shapes[i].action = action
                if !title.isEmpty { model.layout.shapes[i].name = title }
            } else {
                let new = PadShape(name: title.isEmpty ? "My Shape" : title, samples: samples, action: action)
                model.layout.shapes.append(new)
            }
        }
        close()
    }
}
