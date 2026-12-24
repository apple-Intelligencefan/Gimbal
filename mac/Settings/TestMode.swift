import AppKit
import SwiftUI

/// One thing that Gimbal could check without your hands.
struct Checked: Identifiable {
    let step: TestStep
    let good: Bool
    let note: String
    var id: String { step.id }
}

/// Runs the test plan. The background app says what it notices, this decides if the step is done.
final class Tester: ObservableObject {
    enum Outcome { case waiting, good, bad, skipped }

    struct Mark {
        var outcome = Outcome.waiting
        var note = ""
        var seen: Set<String> = []
    }

    @Published private(set) var running = false
    @Published private(set) var finished = false
    @Published private(set) var steps: [TestStep] = []
    @Published private(set) var marks: [String: Mark] = [:]
    @Published private(set) var index = 0
    @Published private(set) var hint = ""
    /// Off: actions are only named. On: they really run.
    @Published var live = false { didSet { if running { call(true) } } }

    private var clock: Timer?
    private var listener: NSObjectProtocol?
    private var awake: NSObjectProtocol?
    private var padClickAt = Date.distantPast

    var step: TestStep? { running && steps.indices.contains(index) ? steps[index] : nil }
    var goodCount: Int { steps.filter { mark($0.id).outcome == .good }.count }

    func mark(_ id: String) -> Mark { marks[id] ?? Mark() }

    /// `only` runs a few chosen steps, for the welcome screen.
    func start(_ config: Config, only: [String]? = nil) {
        stop()
        steps = TestPlan.steps(config).filter { step in
            step.way != .automatic && (only?.contains(step.id) ?? true)
        }
        marks = [:]
        index = 0
        hint = ""
        finished = false
        running = true
        // Without this, macOS slows the clock below while another app is in front.
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Testing the pad")
        listener = DistributedNotificationCenter.default().addObserver(forName: GB.event, object: nil, queue: .main) {
            [weak self] note in self?.heard(note.userInfo)
        }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.call(true) }
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        call(true)
    }

    func stop() {
        guard running else { return }
        running = false
        clock?.invalidate()
        clock = nil
        if let listener = listener { DistributedNotificationCenter.default().removeObserver(listener) }
        listener = nil
        if let awake = awake { ProcessInfo.processInfo.endActivity(awake) }
        awake = nil
        call(false)
    }

    private func call(_ on: Bool) {
        DistributedNotificationCenter.default().postNotificationName(
            GB.test, object: nil, userInfo: ["on": on ? "1" : "0", "live": live ? "1" : "0"], deliverImmediately: true)
    }

    // MARK: Moving through the steps

    func go(to id: String) {
        guard running, let at = steps.firstIndex(where: { $0.id == id }) else { return }
        marks[id] = Mark()
        index = at
        hint = ""
    }

    func answer(_ outcome: Outcome) {
        guard let step = step else { return }
        settle(step.id, outcome, "")
        next()
    }

    private func next() {
        hint = ""
        let after = steps.indices.filter { mark(steps[$0].id).outcome == .waiting }
        if let at = after.first(where: { $0 > index }) ?? after.first {
            index = at
        } else {
            stop()
            finished = true
        }
    }

    private func settle(_ id: String, _ outcome: Outcome, _ note: String) {
        var now = mark(id)
        now.outcome = outcome
        now.note = note
        marks[id] = now
        guard outcome == .good, step?.way == .doing else { return }
        // Leave the check mark up for a moment before moving on.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in
            guard let self = self, self.step?.id == id, self.mark(id).outcome == .good else { return }
            self.next()
        }
    }

    /// Only the step on screen is judged, and only until it is done.
    private func judge(_ id: String, _ good: Bool, _ note: String = "") {
        guard let step = step, step.id == id, mark(id).outcome != .good else { return }
        settle(id, good ? .good : .bad, note)
    }

    private func collect(_ id: String, _ item: String) {
        guard let step = step, step.id == id, mark(id).outcome != .good else { return }
        var now = mark(id)
        now.seen.insert(item)
        marks[id] = now
        hint = ""
        if now.seen.count >= step.needs { settle(id, .good, "\(now.seen.count) different ones") }
    }

    private func heard(_ info: [AnyHashable: Any]?) {
        func text(_ key: String) -> String { info?[key] as? String ?? "" }
        switch text("what") {
        case "open": judge("key", true)
        case "slider":
            let changed = text("changed") == "1"
            let level = text("level").isEmpty ? "" : "\(text("level"))%"
            judge(text("edge"), changed, changed ? level : "The level did not change")
        case "button": collect("buttons", text("id"))
        case "hold": judge("rest", true)
        case "shape": collect("shapes", text("id"))
        case "nomatch": if step?.id == "shapes" { hint = "Not recognized. Try it a little bigger and in one go." }
        case "two": judge("two", true)
        case "typed": judge("type", true)
        case "latch": judge("latch", true)
        case "click": padClickAt = Date()
        case "app": if text("own") == "1" { judge("apps", true, "Layout: \(text("name"))") }
        case "close":
            guard step?.id == "pointer", text("touched") == "1" else { return }
            let still = text("held") == "1"
            judge("pointer", still, still ? "" : "The pointer moved")
        default: break
        }
    }

    /// The Click Here button was pressed. It only counts when the pad let the click through.
    func clicked() {
        guard step?.id == "click" else { return }
        guard Date().timeIntervalSince(padClickAt) < 1.5 else {
            hint = "That was a normal click. Hold the key first, then press."
            return
        }
        let flags = NSApp.currentEvent?.modifierFlags.intersection([.command, .option, .control, .shift]) ?? []
        judge("click", flags.isEmpty, flags.isEmpty ? "" : "The click still carried the key you held")
    }

    // MARK: Report

    func report(_ automatic: [Checked]) -> String {
        func line(_ word: String, _ title: String, _ note: String) -> String {
            let name = title.padding(toLength: 26, withPad: " ", startingAt: 0)
            return "\(word.padding(toLength: 9, withPad: " ", startingAt: 0))\(name)\(note)"
        }
        var out = ["Gimbal \(GB.version), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)", ""]
        for one in automatic { out.append(line(one.good ? "works" : "FAILS", one.step.title, one.note)) }
        for step in steps {
            let result = mark(step.id)
            let word: String
            switch result.outcome {
            case .good: word = "works"
            case .bad: word = "FAILS"
            case .skipped: word = "skipped"
            case .waiting: word = "not done"
            }
            out.append(line(word, step.title, result.note))
        }
        return out.joined(separator: "\n") + "\n"
    }
}

struct TestPage: View {
    @EnvironmentObject var model: SettingsModel
    @EnvironmentObject var tester: Tester
    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Test Mode", line: "Try everything once. Only the apps that are on are in the list.")
            if let step = tester.step {
                StepCard(step: step)
            } else if tester.finished {
                result
            } else {
                begin
            }
            Text("Checked Without You").font(.system(size: 14, weight: .bold)).foregroundColor(model.hot)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(automatic) { one in
                    TestRow(title: one.step.title, note: one.note.isEmpty ? one.step.line : one.note,
                            outcome: one.good ? .good : .bad)
                }
            }
            Text("Checked By Trying").font(.system(size: 14, weight: .bold)).foregroundColor(model.hot)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(byHand) { step in
                    Button { tester.go(to: step.id) } label: {
                        TestRow(title: step.title, note: tester.mark(step.id).note, outcome: tester.mark(step.id).outcome,
                                chosen: tester.step?.id == step.id)
                    }
                    .buttonStyle(.plain)
                    .disabled(!tester.running)
                }
            }
        }
        .onDisappear { tester.stop() }
    }

    private var byHand: [TestStep] {
        tester.steps.isEmpty ? TestPlan.steps(model.config).filter { $0.way != .automatic } : tester.steps
    }

    private var automatic: [Checked] {
        TestPlan.steps(model.config).filter { $0.way == .automatic }.map { step in
            let result = check(step.id)
            return Checked(step: step, good: result.0, note: result.1)
        }
    }

    private func check(_ id: String) -> (Bool, String) {
        let s = model.status, chosen = model.config.switches
        guard s.running else { return (false, "Gimbal is not running") }
        func percent(_ level: Double?) -> (Bool, String) {
            guard let level = level else { return (false, "Not available on this Mac or this output") }
            return (true, "Now at \(Int((level * 100).rounded()))%")
        }
        switch id {
        case "permission": return (s.trusted, s.trusted ? "" : "Turn on Gimbal under Accessibility")
        case "touch": return (s.touch, s.touch ? "" : "No trackpad that Gimbal can read")
        case "volume": return percent(s.volume)
        case "light": return percent(s.light)
        case "icon": return (s.icon == chosen.menuBarIcon, s.icon ? "Shown" : "Hidden")
        case "login": return (s.login == chosen.openAtLogin, s.login ? "Starts with your Mac" : "Does not start by itself")
        case "battery": return (s.battery != nil, s.battery.map { "Now at \($0)%" } ?? "No battery found")
        case let runs where runs.hasPrefix("runs-"):
            let on = model.parts.on.contains { "runs-" + $0.rawValue == runs }
            return (on, on ? "Running" : "Not running yet")
        case "update":
            if GB.updateHost.isEmpty { return (false, "This copy was built without an update address") }
            if model.update.phase == .offline { return (false, "Your server could not be reached") }
            return (model.update.phase != .failed, chosen.autoUpdate ? "On" : "Turned off, the way you chose")
        default: return (false, "")
        }
    }

    private var begin: some View {
        Plate(padding: 22) {
            HStack(spacing: 26) {
                if model.config.isOn(.trackpad) {
                    PadDemo(move: .circle, key: model.config.trigger.title)
                } else {
                    RingsView(loop: 9).frame(width: 190, height: 150)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Ready When You Are").font(.system(size: 19, weight: .bold)).foregroundColor(Ink.sand)
                    Text("\(byHand.count) things to try. Skip what you do not have time for. Your own settings stay exactly as they are.")
                        .font(.system(size: 13)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    Toggle("Really Run The Actions", isOn: $tester.live).font(.system(size: 13)).foregroundColor(Ink.sand)
                    Text(tester.live ? "Buttons and shapes do what they say, so a shape can lock your screen."
                         : "Actions are only named, so nothing unexpected happens. The volume and brightness do move.")
                        .font(.system(size: 11.5)).foregroundColor(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    Button("Start The Test") { tester.start(model.config) }
                        .buttonStyle(SoftButton(color: model.hot, strong: true))
                        .disabled(byHand.isEmpty || (model.config.isOn(.trackpad) && !model.status.trusted))
                }
            }
        }
    }

    private var result: some View {
        let all = tester.steps.count, good = tester.goodCount
        let everything = good == all && automatic.allSatisfy { $0.good }
        return Plate(padding: 22) {
            HStack(spacing: 24) {
                RingsView(loop: 9).frame(width: 190, height: 150)
                VStack(alignment: .leading, spacing: 10) {
                    Text(everything ? "Everything Works" : "\(good) Of \(all) Work")
                        .font(.system(size: 22, weight: .bold)).foregroundColor(Ink.sand)
                    Text(everything ? "Everything did what it should."
                         : "The rows below show what still needs a look.")
                        .font(.system(size: 13)).foregroundColor(Ink.muted)
                    HStack(spacing: 10) {
                        Button("Test Again") { tester.start(model.config) }
                            .buttonStyle(SoftButton(color: model.hot, strong: true))
                        Button("Copy Report") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(tester.report(automatic), forType: .string)
                            model.message = "The report is on your clipboard."
                        }
                        .buttonStyle(SoftButton(color: model.hot))
                        if !GB.updateHost.isEmpty && !GB.fromGitHub {
                            Button("Send To My Server") { model.sendReport(tester.report(automatic)) }
                                .buttonStyle(SoftButton(color: model.hot))
                        }
                    }
                }
            }
        }
    }
}

/// The step you are at: what to do, a moving example, and the answer.
struct StepCard: View {
    @EnvironmentObject var model: SettingsModel
    @EnvironmentObject var tester: Tester
    let step: TestStep

    private var mark: Tester.Mark { tester.mark(step.id) }
    private var number: Int { tester.index + 1 }

    var body: some View {
        Plate(padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 26) {
                    PadDemo(move: step.move, key: model.config.trigger.title)
                        .overlay { if mark.outcome == .good { check } }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Step \(number) Of \(tester.steps.count)").font(.system(size: 12, weight: .bold)).foregroundColor(model.hot)
                        Text(step.title).font(.system(size: 21, weight: .bold)).foregroundColor(Ink.sand)
                        Text(step.line).font(.system(size: 14)).foregroundColor(Ink.sand.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                        extra
                        if !tester.hint.isEmpty || mark.outcome == .bad {
                            Text(tester.hint.isEmpty ? "\(mark.note). You can try again." : tester.hint)
                                .font(.system(size: 12.5, weight: .semibold)).foregroundColor(model.warm)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        answers
                    }
                    .frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)
                }
                progress
            }
        }
    }

    private var check: some View {
        Image(systemName: "checkmark").font(.system(size: 40, weight: .heavy)).foregroundColor(Ink.back)
            .frame(width: 84, height: 84)
            .background(Circle().fill(model.hot))
            .shadow(color: model.hot.opacity(0.6), radius: 20)
            .offset(y: -22)
    }

    @ViewBuilder private var extra: some View {
        if step.id == "click" {
            Button("Click Here") { tester.clicked() }.buttonStyle(SoftButton(color: model.hot, strong: true))
        }
        if step.id == "shapes" {
            let shapes = model.config.forTesting().layout(for: nil).shapes.filter { $0.on }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(shapes.prefix(12)) { shape in
                    let seen = mark.seen.contains(shape.id)
                    ShapePicture(points: shape.samples.first ?? [], color: seen ? Ink.back : model.hot, line: 2.5)
                        .frame(width: 46, height: 42)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(seen ? model.hot : Ink.raised))
                        .help(shape.name)
                }
            }
        }
        if step.needs > 1 {
            Text("\(min(mark.seen.count, step.needs)) of \(step.needs)")
                .font(.system(size: 12.5, weight: .semibold).monospacedDigit()).foregroundColor(Ink.muted)
        }
    }

    private var answers: some View {
        HStack(spacing: 10) {
            if step.way == .asking {
                Button("Yes") { tester.answer(.good) }.buttonStyle(SoftButton(color: model.hot, strong: true))
                Button("No") { tester.answer(.bad) }.buttonStyle(SoftButton(color: model.hot))
            } else {
                Button("It Does Not Work") { tester.answer(.bad) }.buttonStyle(SoftButton(color: model.hot))
            }
            Button("Skip") { tester.answer(.skipped) }.buttonStyle(SoftButton(color: model.hot))
            Spacer()
            Button("Stop") { tester.stop() }.buttonStyle(SoftButton(color: model.hot))
        }
    }

    /// One dot per step.
    private var progress: some View {
        HStack(spacing: 7) {
            ForEach(Array(tester.steps.enumerated()), id: \.element.id) { at, one in
                Circle().fill(color(one, at)).frame(width: at == tester.index ? 12 : 8, height: at == tester.index ? 12 : 8)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 12)
        .accessibilityLabel("Step \(number) of \(tester.steps.count)")
    }

    private func color(_ one: TestStep, _ at: Int) -> Color {
        switch tester.mark(one.id).outcome {
        case .good: return model.hot
        case .bad: return Ink.sand
        case .skipped: return Ink.muted
        case .waiting: return at == tester.index ? model.warm : Ink.dot
        }
    }
}

struct TestRow: View {
    @EnvironmentObject var model: SettingsModel
    let title: String
    let note: String
    let outcome: Tester.Outcome
    var chosen = false

    private var symbol: String {
        switch outcome {
        case .good: return "checkmark.circle.fill"
        case .bad: return "exclamationmark.triangle.fill"
        case .skipped: return "minus.circle"
        case .waiting: return "circle.dotted"
        }
    }

    private var word: String {
        switch outcome {
        case .good: return "Works"
        case .bad: return "Does not work"
        case .skipped: return "Skipped"
        case .waiting: return "Not tested yet"
        }
    }

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold))
                .foregroundColor(outcome == .good ? model.hot : (outcome == .bad ? Ink.sand : Ink.muted))
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand)
                Text(note.isEmpty ? word : note).font(.system(size: 11.5)).foregroundColor(Ink.muted).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(chosen ? Ink.raised : Ink.panel))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
            .strokeBorder(chosen ? model.hot : model.warm.opacity(0.18), lineWidth: 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(word)")
    }
}
