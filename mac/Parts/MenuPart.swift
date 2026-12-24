import AppKit
import Combine

/// Small live figures in the menu bar.
final class MenuPart: NSObject, PartHost {
    private var items: [Gadget: NSStatusItem] = [:]
    private var settings = MenuBarSettings()
    private var changes: AnyCancellable?
    private var beat: Timer?
    private var looking: Timer?

    func apply(_ config: Config) {
        settings = config.parts.menuBar
        let wanted = settings.items.filter { $0.inMenuBar }
        for (gadget, item) in items where !wanted.contains(gadget) { remove(gadget, item) }
        // macOS puts a new item on the left, so the last one goes first.
        for gadget in wanted.reversed() where items[gadget] == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.autosaveName = "gimbal-" + gadget.rawValue
            item.button?.target = self
            item.button?.action = #selector(press(_:))
            item.button?.identifier = NSUserInterfaceItemIdentifier(gadget.rawValue)
            item.button?.toolTip = gadget.title
            items[gadget] = item
            gadget.measures.forEach { Pulse.shared.want($0) }
        }
        if changes == nil {
            let all: [ObservableObjectPublisher] = [
                Hub.shared.objectWillChange, Pulse.shared.objectWillChange, Power.shared.objectWillChange, Music.shared.objectWillChange,
                Probe.shared.objectWillChange, Speaker.shared.objectWillChange, ClipStore.shared.objectWillChange,
            ]
            changes = Publishers.MergeMany(all)
                .throttle(for: .milliseconds(250), scheduler: DispatchQueue.main, latest: true)
                .sink { [weak self] _ in self?.draw() }
        }
        looking?.invalidate()
        looking = nil
        if wanted.contains(where: { Probe.pause($0) != nil }) {
            let timer = Timer(timeInterval: 10, repeats: true) { [weak self] _ in self?.look() }
            timer.tolerance = 3
            RunLoop.main.add(timer, forMode: .common)
            looking = timer
            look()
        }
        draw()
    }

    func stop() {
        changes = nil
        beat?.invalidate()
        beat = nil
        looking?.invalidate()
        looking = nil
        for (gadget, item) in items { remove(gadget, item) }
    }

    private func remove(_ gadget: Gadget, _ item: NSStatusItem) {
        NSStatusBar.system.removeStatusItem(item)
        items[gadget] = nil
        gadget.measures.forEach { Pulse.shared.enough($0) }
    }

    private func look() { items.keys.forEach { Probe.shared.look($0) } }

    @objc private func press(_ button: NSStatusBarButton) {
        guard let name = button.identifier?.rawValue, let gadget = Gadget(rawValue: name), let window = button.window else { return }
        CardPopup.shared.toggle(gadget, at: window.convertToScreen(button.convert(button.bounds, to: nil)), above: false, place: .menuBar)
    }

    // MARK: Drawing

    func draw() {
        guard !items.isEmpty, !Pulse.shared.asleep else { return }
        for (gadget, item) in items {
            let glance = Glance.of(gadget)
            let picture = settings.style != .figure ? graph(gadget, glance) : nil
            let symbol = settings.symbols || (picture == nil && settings.style == .graph)
            item.button?.image = MenuPart.join(symbol ? glance.symbol : nil, picture)
            item.button?.imagePosition = .imageLeading
            let text = settings.style == .graph && picture != nil ? "" : String(glance.main.prefix(22))
            item.button?.attributedTitle = NSAttributedString(
                string: text.isEmpty ? "" : " " + text,
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)])
            item.button?.setAccessibilityLabel("\(gadget.title), \(glance.main), \(glance.line)")
        }
        // Only ticks every second while something really counts.
        let pause = items.keys.map { Glance.beat($0) }.min() ?? 60
        if beat?.isValid != true || beat?.timeInterval != pause {
            beat?.invalidate()
            let first = pause < 60 ? Date().addingTimeInterval(pause) : Glance.lastMinute.addingTimeInterval(60)
            let timer = Timer(fire: first, interval: pause, repeats: true) { [weak self] _ in self?.draw() }
            timer.tolerance = pause * 0.1
            RunLoop.main.add(timer, forMode: .common)
            beat = timer
        }
    }

    private func graph(_ gadget: Gadget, _ glance: Glance) -> NSImage? {
        let pulse = Pulse.shared
        switch gadget {
        case .activity: return MenuPart.columns(pulse.cpuPast, top: 1)
        case .network: return MenuPart.columns(pulse.downPast, top: max(50_000, pulse.downPast.suffix(9).max() ?? 0))
        default: return glance.level.map { MenuPart.ring($0) }
        }
    }

    private static func dots(_ size: NSSize, _ work: @escaping (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            work(rect)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func columns(_ values: [Double], top: Double) -> NSImage {
        dots(NSSize(width: 28, height: 16)) { _ in
            let shown = Array(values.suffix(9))
            for c in 0..<9 {
                let at = c - (9 - shown.count)
                let value = at >= 0 ? shown[at] : 0
                let lit = Int((min(1, value / max(top, 0.0001)) * 5).rounded(.up))
                for r in 0..<5 where r < lit || r == 0 {
                    NSColor.black.withAlphaComponent(r < lit ? 1 : 0.3).setFill()
                    NSBezierPath(ovalIn: NSRect(x: 0.5 + CGFloat(c) * 3, y: 1 + CGFloat(r) * 3, width: 2.1, height: 2.1)).fill()
                }
            }
        }
    }

    private static func ring(_ value: Double) -> NSImage {
        dots(NSSize(width: 16, height: 16)) { _ in
            for i in 0..<12 {
                let a = Double.pi / 2 - Double(i) / 12 * 2 * Double.pi
                let on = value * 12 > Double(i) + 0.01
                let d: CGFloat = on ? 2.8 : 1.8
                let p = NSPoint(x: 8 + CGFloat(cos(a)) * 6.2, y: 8 + CGFloat(sin(a)) * 6.2)
                NSColor.black.withAlphaComponent(on ? 1 : 0.35).setFill()
                NSBezierPath(ovalIn: NSRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)).fill()
            }
        }
    }

    private static func join(_ symbol: String?, _ picture: NSImage?) -> NSImage? {
        let how = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        let sign = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil)?.withSymbolConfiguration(how) }
        guard let sign = sign else { return picture }
        guard let picture = picture else { return sign }
        let gap: CGFloat = 4
        return dots(NSSize(width: sign.size.width + gap + picture.size.width, height: 18)) { rect in
            sign.draw(at: NSPoint(x: 0, y: (rect.height - sign.size.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
            picture.draw(at: NSPoint(x: sign.size.width + gap, y: (rect.height - picture.size.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
        }
    }
}
