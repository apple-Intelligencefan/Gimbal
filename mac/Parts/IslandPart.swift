import AppKit
import Combine
import Network
import SwiftUI

final class IslandModel: ObservableObject {
    @Published var settings = IslandSettings()
    @Published var open = false
    @Published var sign: Sign?
    @Published var tab: Gadget = .music
    @Published var micOn = false
    @Published var barHeight: CGFloat = 24
    /// The width of a real notch, or 0.
    @Published var notch: CGFloat = 0
}

final class IslandPart: NSObject, PartHost {
    let model = IslandModel()
    private var panel: GlassPanel?
    private var hiding: DispatchWorkItem?
    private var opening: DispatchWorkItem?
    private var outside: Any?
    private var flags: Any?
    private var capsOn = NSEvent.modifierFlags.contains(.capsLock)
    private let keys = KeyTap()
    private var net: NWPathMonitor?
    private var online: Bool?
    private var mic: MicWatch?

    static let openSize = CGSize(width: 408, height: 236)

    func apply(_ config: Config) {
        let new = config.parts.island
        if model.settings != new { model.settings = new }
        if !new.tabs.contains(model.tab), let first = new.tabs.first { model.tab = first }
        if panel == nil {
            let made = GlassPanel(level: NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2), takesKeys: true, place: .island)
            made.onEscape = { [weak self] in self?.close() }
            made.show(IslandView(model: model, part: self))
            panel = made
        }
        place()
        watch(new)
    }

    func stop() {
        close()
        hiding?.cancel()
        keys.stop()
        net?.cancel()
        net = nil
        if let flags = flags { NSEvent.removeMonitor(flags) }
        flags = nil
        Speaker.shared.onChange = nil
        Power.shared.onPlug = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
    }

    private func place() {
        guard let panel = panel else { return }
        let screen = NSScreen.screens.first { $0.hasNotch } ?? NSScreen.first
        guard let screen = screen else { return }
        model.barHeight = max(22, screen.frame.maxY - screen.visibleFrame.maxY)
        if screen.hasNotch, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            model.notch = right.minX - left.maxX
        } else {
            model.notch = 0
        }
        let wide = IslandPart.openSize.width + 60, high = IslandPart.openSize.height + 60
        panel.setFrame(NSRect(x: screen.frame.midX - wide / 2, y: screen.frame.maxY - high, width: wide, height: high), display: true)
        panel.orderFrontRegardless()
    }

    // MARK: Opening

    func hover(_ over: Bool) {
        opening?.cancel()
        guard model.settings.hover || model.open else { return }
        let work = DispatchWorkItem { [weak self] in if over { self?.show() } else { self?.close() } }
        opening = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (over ? 0.14 : 0.45), execute: work)
    }

    func show(_ tab: Gadget? = nil) {
        if let tab = tab, model.settings.tabs.contains(tab) { model.tab = tab }
        guard !model.open, panel != nil else { return }
        withAnimation(Theme.shared.spring) {
            model.sign = nil
            model.open = true
        }
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in self?.close() }
    }

    func focus() { panel?.makeKey() }

    func close() {
        if let outside = outside { NSEvent.removeMonitor(outside) }
        outside = nil
        guard model.open else { return }
        withAnimation(Theme.shared.spring) { model.open = false }
        // Gives the keyboard back to the app you were in.
        panel?.resignKey()
    }

    func sign(_ sign: Sign) {
        guard !model.open else { return }
        withAnimation(Theme.shared.spring) { model.sign = sign }
        hiding?.cancel()
        let work = DispatchWorkItem { [weak self] in withAnimation(Theme.shared.spring) { self?.model.sign = nil } }
        hiding = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (sign.level == nil ? 2.4 : 1.3), execute: work)
    }

    // MARK: Signs

    private func watch(_ settings: IslandSettings) {
        Speaker.shared.onChange = settings.volumeSign ? { [weak self] level in
            self?.sign(Sign(symbol: Speaker.symbol(level), title: "Sound", level: level))
        } : nil
        Power.shared.onPlug = settings.powerSign ? { [weak self] plugged in
            let percent = Power.shared.percent.map { "\($0)%" } ?? ""
            self?.sign(Sign(symbol: plugged ? "bolt.fill" : "battery.75", title: plugged ? "Charging" : "On Battery", line: percent))
        } : nil

        keys.light = settings.lightSign ? { [weak self] level in
            self?.sign(Sign(symbol: "sun.max.fill", title: "Brightness", level: level))
        } : nil
        keys.sound = settings.volumeSign
        if settings.lightSign || settings.volumeSign { keys.start() } else { keys.stop() }

        if settings.capsSign && flags == nil {
            flags = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
                guard let self = self else { return }
                let now = event.modifierFlags.contains(.capsLock)
                guard now != self.capsOn else { return }
                self.capsOn = now
                self.sign(Sign(symbol: now ? "capslock.fill" : "capslock", title: "Caps Lock", line: now ? "On" : "Off"))
            }
        } else if !settings.capsSign, let old = flags {
            NSEvent.removeMonitor(old)
            flags = nil
        }

        if settings.netSign && net == nil {
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { [weak self] path in
                let now = path.status == .satisfied
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    defer { self.online = now }
                    guard let before = self.online, before != now else { return }
                    self.sign(Sign(symbol: now ? "wifi" : "wifi.slash", title: now ? "Online Again" : "No Internet"))
                }
            }
            monitor.start(queue: DispatchQueue(label: "local.gimbal.net", qos: .utility))
            net = monitor
        } else if !settings.netSign {
            net?.cancel()
            net = nil
            online = nil
        }

        if settings.micSign && mic == nil {
            let new = MicWatch()
            new.start { [weak self] on in
                DispatchQueue.main.async {
                    guard let self = self, self.model.settings.micSign, self.model.micOn != on else { return }
                    withAnimation(Theme.shared.spring) { self.model.micOn = on }
                    if on { self.sign(Sign(symbol: "mic.fill", title: "Microphone", line: "In Use")) }
                }
            }
            mic = new
        } else if !settings.micSign {
            model.micOn = false
        }
    }
}

/// Takes over the volume and brightness keys, so you see Gimbal's sign and not a second one from macOS.
final class KeyTap {
    var light: ((Double) -> Void)?
    var sound = true
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    func start() {
        guard tap == nil else { return }
        // 14 is the kind of event that the top row of the keyboard sends.
        let mask = CGEventMask(1 << 14)
        let me = Unmanaged.passUnretained(self).toOpaque()
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, info in
                guard let info = info else { return Unmanaged.passUnretained(event) }
                let me = Unmanaged<KeyTap>.fromOpaque(info).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    // Without the permission macOS would switch it off again at once, without end.
                    if let tap = me.tap, AXIsProcessTrusted(), !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(event)
                }
                return me.took(event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: me)
        guard let tap = tap else { return }
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    func stop() {
        guard let old = tap else { return }
        CGEvent.tapEnable(tap: old, enable: false)
        if let source = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(old)
        tap = nil
        source = nil
    }

    private func took(_ event: CGEvent) -> Bool {
        guard let key = NSEvent(cgEvent: event), key.subtype.rawValue == 8 else { return false }
        let code = (key.data1 & 0xFFFF_0000) >> 16
        let down = (key.data1 & 0xFF00) >> 8 == 0xA
        // Holding Shift and Option takes small steps, as macOS does.
        let fine = key.modifierFlags.contains(.shift) && key.modifierFlags.contains(.option)
        let step = fine ? 1.0 / 64 : 1.0 / 16
        switch code {
        case 0, 1, 7:
            guard sound, let level = Sound.level else { return false }
            guard down else { return true }
            if code == 7 {
                Sound.muted.toggle()
            } else {
                Sound.set(level + (code == 0 ? step : -step))
            }
            return true
        case 2, 3:
            guard let light = light, let level = Light.level else { return false }
            guard down else { return true }
            let new = min(1, max(0, level + (code == 2 ? step : -step)))
            Light.set(new)
            DispatchQueue.main.async { light(new) }
            return true
        default: return false
        }
    }
}

struct IslandView: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var hub = Hub.shared
    @ObservedObject private var music = Music.shared
    @ObservedObject var model: IslandModel
    let part: IslandPart
    @State private var dropping = false

    private enum Mood { case open, sign, live, still }

    private var mood: Mood {
        if model.open { return .open }
        if model.sign != nil { return .sign }
        return model.settings.live && live != nil ? .live : .still
    }

    /// What is going on right now, for the closed pill.
    private var live: Gadget? {
        if hub.timerRunning { return .timer }
        if hub.data.roundEnd != nil { return .pomodoro }
        if hub.data.watchStart != nil { return .stopwatch }
        if music.track?.playing == true { return .music }
        return hub.awakeUntil != nil ? .keepAwake : nil
    }

    private var size: CGSize {
        let still = max(CGFloat(model.settings.width), model.notch > 0 ? model.notch + 12 : 0)
        switch mood {
        case .open: return IslandPart.openSize
        case .sign: return CGSize(width: max(320, model.notch + 180), height: model.barHeight + 8)
        case .live: return CGSize(width: still + (model.notch > 0 ? 120 : 40), height: model.barHeight)
        case .still: return CGSize(width: still, height: model.barHeight)
        }
    }

    private var shape: UnevenPill { UnevenPill(round: model.open ? 30 : model.barHeight / 2) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                Color.clear
                switch mood {
                case .open: IslandOpen(model: model, part: part).transition(.opacity)
                case .sign: if let sign = model.sign { SignRow(sign: sign).padding(.horizontal, 20).frame(maxHeight: .infinity).transition(.opacity) }
                case .live: if let live = live { closed(live).transition(.opacity) }
                case .still: still
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            // Behind a real notch the pill is black, so the two become one.
            .background(shape.fill(Color.black.opacity(model.notch > 0 ? 1 : 0)))
            .glass(shape, strong: true, lift: model.open ? 16 : 0)
            .contentShape(shape)
            .onHover { part.hover($0) }
            .onTapGesture { if !model.open { part.show() } }
            .onDrop(of: [.fileURL], isTargeted: $dropping) { Drops.files($0) { hub.shelve($0) } }
            .onChange(of: dropping) { over in if over { part.show(.shelf) } }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .ignoresSafeArea()
    }

    private var still: some View {
        HStack(spacing: 5) {
            ForEach(0..<5, id: \.self) { i in
                Circle().fill(i == 2 ? theme.hot : Ink.dot).frame(width: i == 2 ? 5 : 3.5, height: i == 2 ? 5 : 3.5)
            }
            if model.micOn { Circle().fill(Color.orange).frame(width: 6, height: 6) }
        }
        .frame(maxHeight: .infinity)
        .opacity(model.notch > 0 ? 0 : 1)
        .accessibilityLabel("Gimbal")
    }

    private func closed(_ gadget: Gadget) -> some View {
        GlanceReader(gadget: gadget) { glance in
            HStack(spacing: 7) {
                Image(systemName: glance.symbol).font(.system(size: 11, weight: .bold)).foregroundColor(theme.hot)
                Text(glance.main).font(.system(size: 11.5, weight: .bold).monospacedDigit()).foregroundColor(Ink.sand).lineLimit(1)
                Spacer(minLength: model.notch > 0 ? model.notch : 4)
                if model.micOn { Circle().fill(Color.orange).frame(width: 6, height: 6) }
                if let level = glance.level { DotBar(value: level, count: 8).frame(width: 40) }
            }
            .padding(.horizontal, 12).frame(maxHeight: .infinity)
        }
    }
}

/// Flat at the top, where it touches the edge of the screen, and round below.
struct UnevenPill: InsettableShape {
    var round: CGFloat
    var inset: CGFloat = 0
    var animatableData: CGFloat {
        get { round }
        set { round = newValue }
    }

    func inset(by amount: CGFloat) -> UnevenPill {
        var copy = self
        copy.inset += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let box = CGRect(x: rect.minX + inset, y: rect.minY, width: max(0, rect.width - inset * 2), height: max(0, rect.height - inset))
        let r = max(0, min(round - inset, box.height, box.width / 2))
        var path = Path()
        path.move(to: CGPoint(x: box.minX, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - r))
        path.addQuadCurve(to: CGPoint(x: box.maxX - r, y: box.maxY), control: CGPoint(x: box.maxX, y: box.maxY))
        path.addLine(to: CGPoint(x: box.minX + r, y: box.maxY))
        path.addQuadCurve(to: CGPoint(x: box.minX, y: box.maxY - r), control: CGPoint(x: box.minX, y: box.maxY))
        path.closeSubpath()
        return path
    }
}

struct IslandOpen: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject var model: IslandModel
    let part: IslandPart

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(model.settings.tabs) { tab in
                    let chosen = model.tab == tab
                    Button { withAnimation(theme.spring) { model.tab = tab } } label: {
                        Image(systemName: tab.symbol).font(.system(size: 12, weight: .semibold))
                            .foregroundColor(chosen ? Ink.back : Ink.muted)
                            .frame(width: 30, height: 24)
                            .background(Capsule(style: .circular).fill(chosen ? theme.hot : Ink.veil.opacity(0.06)))
                            .contentShape(Capsule(style: .circular))
                    }
                    .buttonStyle(.plain).help(tab.title).accessibilityLabel(tab.title)
                }
                Spacer(minLength: 0)
                Button { Stage.shared.openSettings() } label: { Image(systemName: "gearshape.fill").font(.system(size: 12)).foregroundColor(Ink.muted) }
                    .buttonStyle(.plain).accessibilityLabel("Settings")
            }
            .padding(.top, max(10, model.barHeight * (model.notch > 0 ? 1 : 0.4))).padding(.horizontal, 16)
            GadgetCard(gadget: model.tab, size: .medium)
                .id(model.tab)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .simultaneousGesture(TapGesture().onEnded { part.focus() })
        }
    }
}
