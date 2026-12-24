import SwiftUI

/// The first time Gimbal opens: the rings come together, you pick your apps, and then it helps with what they need.
struct WelcomeView: View {
    enum Step: Int { case hello, pick, permission, slide, done }

    @EnvironmentObject var model: SettingsModel
    @EnvironmentObject var tester: Tester
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var step: Step
    @State private var shown = false
    @State private var picked: Set<Part> = [.trackpad]
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 10)]

    init(step: Step = .hello) { _step = State(initialValue: step) }

    var body: some View {
        ZStack {
            BackdropView(kind: model.config.look.backdrop, moves: model.config.look.backdropMoves).ignoresSafeArea()
            VStack(spacing: 0) {
                RingsView().frame(maxWidth: .infinity).frame(height: step == .hello ? 400 : (step == .pick ? 190 : 250))
                VStack(spacing: 14) {
                    words
                }
                .frame(maxWidth: 560)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 14)
                Spacer(minLength: 12)
                HStack(spacing: 8) {
                    ForEach(0..<5, id: \.self) { i in
                        Circle().fill(i <= step.rawValue ? model.hot : Ink.dot).frame(width: 8, height: 8)
                    }
                }
                .padding(.bottom, 10)
                .accessibilityHidden(true)
                Button("Skip") { leave() }.buttonStyle(.plain).font(.system(size: 12)).foregroundColor(Ink.muted)
                    .padding(.bottom, 22)
            }
        }
        .animation(still ? nil : Animation.easeInOut(duration: 0.45), value: step)
        .onAppear {
            withAnimation(still ? nil : Animation.easeOut(duration: 0.7).delay(1.1)) { shown = true }
        }
        .onChange(of: model.status.trusted) { trusted in
            if trusted && step == .permission { afterPermission() }
        }
        .onChange(of: tester.finished) { done in
            if done && step == .slide { step = .done }
        }
        .onDisappear { tester.stop() }
    }

    @ViewBuilder private var words: some View {
        switch step {
        case .hello:
            title("Gimbal", "One app that holds all the small tools your Mac misses. You only add the ones you want.")
            big("Start") { step = .pick }
        case .pick:
            title("Pick Your Apps", "Each one gets its own tab. You can add or remove them at any time.")
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Array(Part.allCases.enumerated()), id: \.element) { i, part in choice(part).lifts(1.03).arrive(i, rise: 12) }
            }
            big(picked.isEmpty ? "Choose Later" : "Add \(picked.count)") { addPicked() }
        case .permission:
            title("One Permission", "Turn on Gimbal under Accessibility. It needs that to hold the pointer still, move windows and press keys for you. This screen moves on by itself.")
            big(model.status.running ? "Open Accessibility" : "Start Gimbal") {
                if model.status.running {
                    model.askPermission()
                    model.openPrivacySettings()
                } else {
                    model.startAgent()
                }
            }
        case .slide:
            title("Try It", "Hold \(model.config.trigger.title) and slide one finger up and down along the right edge.")
            PadDemo(move: .right, key: model.config.trigger.title)
        case .done:
            title("That Is It", "Your apps are in the list on the left. Click one to change everything the way you like.")
            big("Open Gimbal") { leave() }
        }
    }

    private func choice(_ part: Part) -> some View {
        let on = picked.contains(part)
        return Button {
            if on { picked.remove(part) } else { picked.insert(part) }
        } label: {
            HStack(spacing: 10) {
                PartIcon(part: part, size: 30, lit: on)
                Text(part.title).font(.system(size: 13, weight: .semibold)).foregroundColor(Ink.sand)
                Spacer(minLength: 0)
            }
            .padding(9)
            .glass(round: 16, strong: on, inside: true)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? model.hot : Color.clear, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func title(_ title: String, _ line: String) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.system(size: 32, weight: .heavy)).foregroundColor(Ink.sand)
            Text(line).font(.system(size: 14.5)).foregroundColor(Ink.muted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func big(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(Ink.back)
                .padding(.horizontal, 24).frame(height: 38)
                .background(Capsule(style: .circular).fill(model.hot))
                .contentShape(Capsule(style: .circular))
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
    }

    private func addPicked() {
        for part in Part.allCases where picked.contains(part) { model.add(part, open: false) }
        let asks: Set<Part> = [.trackpad, .windows, .island, .clipboard]
        if picked.isDisjoint(with: asks) { step = .done } else if model.status.trusted { afterPermission() } else { step = .permission }
    }

    private func afterPermission() {
        guard picked.contains(.trackpad) else {
            step = .done
            return
        }
        step = .slide
        tester.start(model.config, only: ["right"])
    }

    private func leave() {
        tester.stop()
        model.config.welcomed = true
        model.place = .apps
    }
}
