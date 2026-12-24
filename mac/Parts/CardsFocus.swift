import SwiftUI

struct TimerCard: View {
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var live = Live.shared
    let size: GadgetSize

    var body: some View {
        TimelineView(.periodic(from: .now, by: hub.timerRunning ? 1 : 3600)) { time in
            let glance = Glance.of(.timer, time.date)
            if size == .small {
                VStack(spacing: 6) {
                    ring(glance)
                    buttons
                }
            } else {
                HStack(spacing: 14) {
                    ring(glance).aspectRatio(1, contentMode: .fit)
                    VStack(alignment: .leading, spacing: 9) {
                        Text(glance.line).quiet(12)
                        presets.fixedSize()
                        buttons
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func ring(_ glance: Glance) -> some View {
        ZStack {
            DotRing(value: glance.level ?? 0)
            Text(glance.main).font(.system(size: size == .small ? 19 : 25, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(Ink.sand)
        }
    }

    private var presets: some View {
        HStack(spacing: 5) {
            ForEach([5, 10, 25, 45], id: \.self) { minutes in
                Button("\(minutes)") { hub.startTimer(minutes: Double(minutes)) }.buttonStyle(PillButton())
                    .accessibilityLabel("\(minutes) minutes")
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button { hub.addToTimer(minutes: -1) } label: { Image(systemName: "minus") }.buttonStyle(DropButton(size: 26))
                .accessibilityLabel("One minute less")
            Button { hub.toggleTimer(standard: live.choices.timerMinutes) } label: {
                Image(systemName: hub.timerRunning ? "pause.fill" : "play.fill")
            }
            .buttonStyle(DropButton(size: 30, on: true)).accessibilityLabel(hub.timerRunning ? "Pause" : "Start")
            Button { hub.addToTimer(minutes: 1) } label: { Image(systemName: "plus") }.buttonStyle(DropButton(size: 26))
                .accessibilityLabel("One minute more")
            if size != .small {
                Button { hub.stopTimer() } label: { Image(systemName: "xmark") }.buttonStyle(DropButton(size: 26)).accessibilityLabel("Stop")
            }
        }
    }
}

struct FocusCard: View {
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var live = Live.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: hub.data.roundEnd != nil ? 1 : 3600)) { time in
            let glance = Glance.of(.pomodoro, time.date)
            VStack(spacing: 6) {
                ZStack {
                    DotRing(value: glance.level ?? 0)
                    VStack(spacing: 0) {
                        Text(glance.main).font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(Ink.sand)
                        Text(glance.line).quiet(9.5)
                    }
                }
                HStack(spacing: 8) {
                    Button(hub.data.roundEnd == nil ? "Start" : "Stop") { hub.toggleRound(live.choices) }
                        .buttonStyle(PillButton(on: hub.data.roundEnd == nil))
                    Text(hub.data.roundDay == Clock.day(time.date) ? "\(hub.data.rounds) Today" : "0 Today").quiet(10.5)
                }
            }
        }
    }
}

struct WatchCard: View {
    @ObservedObject private var hub = Hub.shared

    var body: some View {
        VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: hub.data.watchStart == nil ? 3600 : 0.1)) { _ in
                let t = hub.watchTime
                Text(Clock.left(floor(t)) + String(format: ".%d", Int(t * 10) % 10))
                    .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(Ink.sand)
                    .minimumScaleFactor(0.6).lineLimit(1)
            }
            HStack(spacing: 8) {
                Button { hub.toggleWatch() } label: { Image(systemName: hub.data.watchStart == nil ? "play.fill" : "pause.fill") }
                    .buttonStyle(DropButton(size: 32, on: true)).accessibilityLabel("Start or pause")
                Button { hub.data.laps.insert(hub.watchTime, at: 0) } label: { Image(systemName: "flag.fill") }
                    .buttonStyle(DropButton(size: 28)).disabled(hub.data.watchStart == nil).accessibilityLabel("Lap")
                Button { hub.resetWatch() } label: { Image(systemName: "arrow.counterclockwise") }
                    .buttonStyle(DropButton(size: 28)).accessibilityLabel("Reset")
            }
            ForEach(Array(hub.data.laps.prefix(2).enumerated()), id: \.offset) { i, lap in
                HStack {
                    Text("Lap \(hub.data.laps.count - i)").quiet(10.5)
                    Spacer()
                    Text(Clock.left(lap)).loud(10.5)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}

struct TodoCard: View {
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var theme = Theme.shared
    @State private var new = ""
    let size: GadgetSize

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            CardHead(gadget: .todo, end: "\(hub.data.todos.filter { !$0.done }.count)")
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(hub.data.todos) { todo in row(todo) }
                }
            }
            HStack(spacing: 6) {
                TextField("Add Something", text: $new).textFieldStyle(.plain).font(.system(size: 12)).foregroundColor(Ink.sand).onSubmit(add)
                if hub.data.todos.contains(where: { $0.done }) {
                    Button { withAnimation(theme.spring) { hub.data.todos.removeAll { $0.done } } } label: { Image(systemName: "checkmark.circle") }
                        .buttonStyle(.plain).foregroundColor(Ink.muted).help("Clear what is done").accessibilityLabel("Clear what is done")
                }
            }
            .padding(.horizontal, 8).frame(height: 24).background(Capsule(style: .circular).fill(Color.white.opacity(0.08)))
        }
    }

    private func row(_ todo: Todo) -> some View {
        Button {
            guard let i = hub.data.todos.firstIndex(where: { $0.id == todo.id }) else { return }
            withAnimation(theme.quick) { hub.data.todos[i].done.toggle() }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: todo.done ? "checkmark.circle.fill" : "circle").foregroundColor(todo.done ? theme.hot : Ink.muted)
                Text(todo.text).strikethrough(todo.done).foregroundColor(todo.done ? Ink.muted : Ink.sand).lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.system(size: 12, weight: .medium)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func add() {
        let text = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        withAnimation(theme.spring) { hub.data.todos.insert(Todo(text: text), at: 0) }
        new = ""
    }
}

struct NoteCard: View {
    @ObservedObject private var hub = Hub.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            CardHead(gadget: .note)
            ZStack(alignment: .topLeading) {
                if hub.data.note.isEmpty { Text("Write Something").quiet(12.5).padding(.leading, 5).padding(.top, 1) }
                TextEditor(text: $hub.data.note)
                    .font(.system(size: 12.5)).foregroundColor(Ink.sand).scrollContentBackground(.hidden).background(Color.clear)
            }
        }
    }
}

struct CounterCard: View {
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        VStack(spacing: 8) {
            Text("\(hub.data.counter)").font(.system(size: 42, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(Ink.sand).contentTransition(.numericText()).minimumScaleFactor(0.4).lineLimit(1)
                .animation(theme.spring, value: hub.data.counter)
            HStack(spacing: 8) {
                Button { hub.data.counter -= 1 } label: { Image(systemName: "minus") }.buttonStyle(DropButton(size: 28)).accessibilityLabel("Minus one")
                Button { hub.data.counter += 1 } label: { Image(systemName: "plus") }.buttonStyle(DropButton(size: 34, on: true)).accessibilityLabel("Plus one")
                Button { hub.data.counter = 0 } label: { Image(systemName: "arrow.counterclockwise") }.buttonStyle(DropButton(size: 28)).accessibilityLabel("Reset")
            }
        }
        .frame(maxHeight: .infinity)
    }
}

struct BreatheCard: View {
    @ObservedObject private var theme = Theme.shared
    @State private var start: Date?

    var body: some View {
        Group {
            if let start = start {
                TimelineView(.animation(minimumInterval: 1 / 30)) { time in
                    let t = time.date.timeIntervalSince(start)
                    let wave = (1 - cos(t / 4 * Double.pi)) / 2
                    ZStack {
                        Circle().fill(theme.hot.opacity(0.14 + 0.16 * wave)).scaleEffect(0.45 + 0.55 * wave)
                        DotRing(value: t / 60, count: 32).scaleEffect(0.5 + 0.5 * wave)
                        Text(Int(t / 4) % 2 == 0 ? "In" : "Out").loud(15, .bold)
                    }
                    .onChange(of: t >= 60) { over in if over { self.start = nil } }
                }
            } else {
                VStack(spacing: 9) {
                    Image(systemName: "wind").font(.system(size: 28, weight: .semibold)).foregroundColor(theme.hot)
                    Button("Breathe") { start = Date() }.buttonStyle(PillButton(on: true))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
