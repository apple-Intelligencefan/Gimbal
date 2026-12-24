import AppKit
import Combine
import SwiftUI

/// One app inside the helper. It uses nothing at all until `apply` is called.
protocol PartHost: AnyObject {
    /// Switches it on, and is called again after a change of the settings or the displays.
    func apply(_ config: Config)
    func stop()
}

/// Starts and stops the parts. Everything they share comes through here.
final class Stage {
    static let shared = Stage()
    private(set) var config = Store.load()
    private var running = Set<Part>()
    let started = Date()
    /// Gimbal itself stops. Things you chose to keep, such as a wallpaper, stay as they are.
    private(set) var leaving = false
    /// The trial in the build: everything runs, and nothing of yours is written.
    var trying = false { didSet { AppleDock.handsOff = trying } }

    lazy var dock = DockPart()
    lazy var island = IslandPart()
    lazy var widgets = WidgetPart()
    lazy var menuBar = MenuPart()
    lazy var windows = WindowPart()
    lazy var clipboard = ClipPart()
    lazy var wallpapers = WallPart()
    lazy var files = FilesPart()
    lazy var cargo = CargoPart()
    lazy var colors = ColorsPart()

    private func host(_ part: Part) -> PartHost? {
        switch part {
        case .trackpad: return nil
        case .dock: return dock
        case .island: return island
        case .widgets: return widgets
        case .menuBar: return menuBar
        case .windows: return windows
        case .clipboard: return clipboard
        case .wallpapers: return wallpapers
        case .files: return files
        case .cargo: return cargo
        case .colors: return colors
        }
    }

    func adopt(_ new: Config) {
        config = new
        Theme.shared.adopt(new)
        if Live.shared.choices != new.parts.gadgets { Live.shared.choices = new.parts.gadgets }
        Hub.shared.sign = { [weak self] symbol, title, line in self?.sign(symbol, title, line) }
        for part in Part.allCases where part != .trackpad {
            if new.isOn(part) {
                running.insert(part)
                host(part)?.apply(new)
            } else if running.remove(part) != nil {
                host(part)?.stop()
            }
        }
        if !new.parts.dock.on || !new.parts.dock.hideApple { AppleDock.restore() }
    }

    func isRunning(_ part: Part) -> Bool { running.contains(part) }

    /// For a part that changes a setting itself, such as a widget you dragged.
    func change(_ edit: (inout Config) -> Void) {
        if trying {
            var copy = config
            edit(&copy)
            adopt(copy)
        } else {
            adopt(Store.change(edit))
        }
    }

    func stop() {
        leaving = true
        for part in running { host(part)?.stop() }
        running = []
        CardPopup.shared.close()
        Hub.shared.saveNow()
        AppleDock.restore()
    }

    func sleep(_ asleep: Bool) {
        Pulse.shared.sleep(asleep)
        ClipStore.shared.rest(asleep)
        if !asleep { menuBar.draw() }
    }

    /// A short sign, in the notch when it is on and by itself when it is not.
    func sign(_ symbol: String, _ title: String, _ line: String = "", level: Double? = nil) {
        if running.contains(.island) {
            island.sign(Sign(symbol: symbol, title: title, line: line, level: level))
        } else {
            SignPopup.shared.show(Sign(symbol: symbol, title: title, line: line, level: level))
        }
    }

    func openSettings() {
        let app = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Gimbal Settings.app")
        let how = NSWorkspace.OpenConfiguration()
        how.activates = true
        NSWorkspace.shared.openApplication(at: app, configuration: how, completionHandler: nil)
    }
}

/// The display that has the menu bar.
extension NSScreen {
    static var first: NSScreen? { screens.first }

    var hasNotch: Bool { safeAreaInsets.top > 0 }

    static func under(_ point: NSPoint) -> NSScreen? { screens.first { $0.frame.contains(point) } ?? first }
}

struct Sign: Equatable {
    var symbol: String
    var title: String
    var line = ""
    var level: Double?
}

/// Says whether a view can be seen. Hidden widgets measure nothing.
private struct ShownKey: EnvironmentKey { static let defaultValue = true }

extension EnvironmentValues {
    var shown: Bool {
        get { self[ShownKey.self] }
        set { self[ShownKey.self] = newValue }
    }
}

/// Watches everything a widget can show, so its few words are always right.
struct GlanceReader<Content: View>: View {
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var pulse = Pulse.shared
    @ObservedObject private var power = Power.shared
    @ObservedObject private var music = Music.shared
    @ObservedObject private var probe = Probe.shared
    @ObservedObject private var speaker = Speaker.shared
    @ObservedObject private var live = Live.shared
    @ObservedObject private var clips = ClipStore.shared
    let gadget: Gadget
    @ViewBuilder let content: (Glance) -> Content

    var body: some View {
        TimelineView(.periodic(from: Glance.lastMinute, by: Glance.beat(gadget))) { time in
            content(Glance.of(gadget, time.date))
        }
        .modifier(Needs(kinds: gadget.measures))
        .modifier(Looks(gadget: gadget))
    }
}

extension Glance {
    /// Starting on the minute keeps every clock in step.
    static var lastMinute: Date {
        let now = Date().timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (now / 60).rounded(.down) * 60)
    }

    /// Seconds between two drawings.
    static func beat(_ gadget: Gadget) -> Double {
        let data = Hub.shared.data
        switch gadget {
        case .timer: return data.timerEnd != nil ? 1 : 60
        case .pomodoro: return data.roundEnd != nil ? 1 : 60
        case .stopwatch: return data.watchStart != nil ? 1 : 60
        case .music: return Music.shared.track?.playing == true ? 5 : 60
        default: return 60
        }
    }
}

extension Gadget {
    var measures: [Pulse.Kind] {
        switch self {
        case .activity: return [.load, .graphics]
        case .network: return [.network]
        case .wifi: return [.wifi]
        case .heat: return [.heat]
        default: return []
        }
    }
}

/// What a click and a scroll on a small widget do.
enum GadgetAct {
    /// false means there is nothing to do at once, so the card opens instead.
    static func click(_ gadget: Gadget) -> Bool {
        let hub = Hub.shared
        switch gadget {
        case .lock: Actions.run(PadAction(.lockScreen))
        case .timer: hub.toggleTimer(standard: Live.shared.choices.timerMinutes)
        case .pomodoro: hub.toggleRound(Live.shared.choices)
        case .stopwatch: hub.toggleWatch()
        case .keepAwake: if hub.awakeUntil == nil { hub.stayAwake(minutes: 0) } else { hub.sleepAgain() }
        case .appearance: Appearance.toggle()
        case .colors: hub.pickColor()
        case .counter: hub.data.counter += 1
        case .music:
            guard Music.shared.track != nil else { return false }
            Music.shared.toggle()
        default: return false
        }
        return true
    }

    /// One step is one notch of a mouse wheel, or a little movement of two fingers.
    static func scroll(_ gadget: Gadget, steps: Int) -> Bool {
        switch gadget {
        case .timer: Hub.shared.addToTimer(minutes: Double(steps))
        case .sound, .music: Speaker.shared.set(Speaker.shared.level + Double(steps) * 0.03)
        case .counter: Hub.shared.data.counter += steps
        default: return false
        }
        return true
    }
}

/// Knows where a view is on the screen, so a card can open right above it.
final class Spot {
    fileprivate weak var view: NSView?

    var rect: NSRect? {
        guard let view = view, let window = view.window else { return nil }
        return window.convertToScreen(view.convert(view.bounds, to: nil))
    }
}

struct SpotReader: NSViewRepresentable {
    let spot: Spot

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        spot.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { spot.view = view }
}

/// The card of a widget that opens from the Dock and the menu bar.
final class CardPopup {
    static let shared = CardPopup()
    private var panel: GlassPanel?
    private var outside: Any?
    private(set) var open: String?
    private var closedAt = Date.distantPast
    private var closedName: String?

    func toggle(_ gadget: Gadget, at anchor: NSRect, above: Bool, place: SkinPlace) {
        let size = gadget.cardSize
        toggle(gadget.rawValue, size: CGSize(width: size.width, height: size.height), at: anchor, above: above, place: place) {
            GadgetCard(gadget: gadget, size: size)
        }
    }

    func toggle<V: View>(_ name: String, size: CGSize, at anchor: NSRect, above: Bool, place: SkinPlace, @ViewBuilder _ content: () -> V) {
        // The click that closed it a moment ago was meant to close it, not to open it again.
        if closedName == name && Date().timeIntervalSince(closedAt) < 0.3 { return }
        if open == name {
            close()
            return
        }
        close()
        let screen = NSScreen.under(NSPoint(x: anchor.midX, y: anchor.midY)) ?? NSScreen.screens[0]
        let margin: CGFloat = 22
        let wide = size.width + margin * 2, high = size.height + margin * 2
        var x = anchor.midX - wide / 2
        x = min(screen.frame.maxX - wide, max(screen.frame.minX, x))
        let y = above ? anchor.maxY + 10 - margin : anchor.minY - 8 - high + margin
        let new = GlassPanel(level: .popUpMenu, takesKeys: true, place: place)
        new.onEscape = { [weak self] in self?.close() }
        new.show(PopIn(above: above) {
            content().frame(width: size.width, height: size.height).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .glass(round: 24, strong: true, lift: 14)
        }.padding(margin))
        new.setFrame(NSRect(x: x, y: y, width: wide, height: high), display: true)
        new.orderFrontRegardless()
        new.makeKey()
        panel = new
        open = name
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.close() }
    }

    func close() {
        guard let old = panel else { return }
        if let outside = outside { NSEvent.removeMonitor(outside) }
        outside = nil
        closedAt = Date()
        closedName = open
        open = nil
        panel = nil
        old.leave()
    }
}

/// A card that grows out of the thing you clicked.
struct PopIn<Content: View>: View {
    @ObservedObject private var theme = Theme.shared
    @State private var there = false
    let above: Bool
    @ViewBuilder let content: Content

    private var done: Bool { there || !theme.motion }
    private var big: CGFloat { done ? 1 : 0.8 }
    private var down: CGFloat { if done { return 0 } else { return above ? 14 : -14 } }

    var body: some View {
        content
            .scaleEffect(big, anchor: above ? .bottom : .top)
            .offset(y: down)
            .opacity(done ? 1 : 0)
            .onAppear {
                Haptic.tap()
                withAnimation(theme.bouncy) { there = true }
            }
    }
}

/// The signs for when the notch is off.
final class SignPopup {
    static let shared = SignPopup()
    private var panel: GlassPanel?
    private var hiding: DispatchWorkItem?

    func show(_ sign: Sign) {
        guard let screen = NSScreen.first else { return }
        let new = panel ?? GlassPanel(level: .statusBar, place: .island)
        new.ignoresMouseEvents = true
        new.show(SignRow(sign: sign).padding(.horizontal, 18).frame(width: 300, height: 52)
            .glass(Capsule(style: .circular), strong: true, lift: 10).padding(20))
        new.setFrame(NSRect(x: screen.frame.midX - 170, y: screen.visibleFrame.maxY - 100, width: 340, height: 92), display: true)
        new.orderFrontRegardless()
        panel = new
        hiding?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.panel?.orderOut(nil)
            self?.panel = nil
        }
        hiding = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: work)
    }
}

struct SignRow: View {
    @ObservedObject private var theme = Theme.shared
    let sign: Sign

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: sign.symbol).font(.system(size: 17, weight: .bold)).foregroundColor(theme.hot).frame(width: 24)
            if let level = sign.level {
                DotBar(value: level, count: 26)
                Text("\(Int((level * 100).rounded()))").font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(Ink.sand).frame(width: 30, alignment: .trailing)
            } else {
                Text(sign.title).loud(13, .bold).lineLimit(1)
                Spacer(minLength: 6)
                Text(sign.line).quiet(12).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
