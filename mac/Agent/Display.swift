import AppKit

/// What the small on screen display is showing right now.
enum Card {
    case none
    case slider(zone: Engine.Zone, title: String, symbol: String, level: Double?, steps: Int, direction: Int)
    case buttons(index: Int?, held: Bool)
    case stroke([Pt])
    case flash(title: String, symbol: String, good: Bool)
    case formed(Drawn)
}

/// What you drew, on its way to the clean drawing, and then into the app that opens.
struct Drawn {
    /// On the pad, from 0 to 1.
    var from: [Pt]
    /// The clean drawing, in its own size.
    var to: [Pt]
    var wide: Double
    var title: String
    var symbol: String
    var icon: NSImage?
    var leaving = false
}

/// Owns the display window. It is only on screen, and only redrawn, while there is something to show.
final class Display {
    var layout = PadLayout.everywhere
    private var config = Config()
    private var panel: NSPanel?
    private var view: DisplayView?
    private var hiding: DispatchWorkItem?
    private var ticker: Timer?
    private var padOpen = false
    private var anchor = NSPoint.zero

    var drawn: (pictures: Int, level: Double) { view?.drawn ?? (pictures: 0, level: 0) }

    private var whole: Bool { config.look.style == .wholePad }
    private var smooth: Bool {
        config.switches.animations && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    func apply(_ new: Config) {
        config = new
        view?.adopt(new)
        if !new.switches.display { hideNow() }
    }

    func open() {
        padOpen = true
        anchor = NSEvent.mouseLocation
        if whole { show(.none) }
    }

    func close() {
        padOpen = false
        guard let view = view else { return }
        // A result stays readable for a moment after the key is let go.
        if case .flash = view.card { return }
        if case .formed = view.card { return }
        hide(after: 0)
    }

    func slider(_ zone: Engine.Zone, _ driver: SliderDriver, at p: Pt) {
        view?.finger = p
        show(.slider(
            zone: zone, title: driver.slot.kind == .custom ? customTitle(driver) : driver.slot.kind.title,
            symbol: driver.slot.kind.symbol, level: driver.level, steps: driver.steps,
            direction: driver.direction))
    }

    private func customTitle(_ driver: SliderDriver) -> String {
        if driver.direction == 0 { return "\(driver.slot.up.title) / \(driver.slot.down.title)" }
        return driver.direction > 0 ? driver.slot.up.title : driver.slot.down.title
    }

    func buttons(_ index: Int?, held: Bool, at p: Pt) {
        view?.finger = p
        show(.buttons(index: index, held: held))
    }

    func stroke(_ points: [Pt]) {
        guard config.switches.trail else { return }
        view?.finger = points.last
        show(.stroke(points))
    }

    func flash(_ title: String, symbol: String, good: Bool) {
        guard config.switches.results else {
            fadeSoon()
            return
        }
        show(.flash(title: title, symbol: symbol, good: good))
        if smooth && good { view?.startRipple() }
        animate()
        hide(after: good ? 0.95 : 0.7)
    }

    /// The finger was lifted. Leaves the last value on screen for a moment.
    func fadeSoon() {
        guard let view = view, panel?.isVisible == true else { return }
        view.finger = nil
        if case .flash = view.card { return }
        if case .formed = view.card { return }
        hide(after: 0.55)
    }

    // MARK: Drawings

    /// Your line turns into the drawing that it looks like, and waits there until you let go of the key.
    func form(_ line: [Pt], into shape: PadShape, wide: Double) {
        let action = shape.action
        var clean = config.look.drawing == .clean ? shape.samples.first ?? [] : []
        // Your own line, only without the trembling. The shape itself is in real proportions.
        if clean.count < 2 { clean = Recognizer.smooth(line.map { Pt(x: $0.x * wide, y: $0.y) }) }
        let pair = Recognizer.pair(line.map { Pt(x: $0.x * wide, y: $0.y) }, clean)
        var icon: NSImage?
        if action.kind == .open, !action.value.isEmpty, !action.value.contains("://") {
            icon = NSWorkspace.shared.icon(forFile: (action.value as NSString).expandingTildeInPath)
        }
        guard config.switches.display else { return }
        view?.finger = nil
        view?.restart()
        show(.formed(Drawn(
            from: pair.from.map { Pt(x: $0.x / wide, y: $0.y) }, to: pair.to, wide: wide,
            title: "\(shape.name)  →  \(action.title)", symbol: action.kind.symbol, icon: icon)))
    }

    /// The key went up.
    func release() {
        guard let view = view, case .formed(var drawn) = view.card else { return }
        guard smooth, config.switches.opening else {
            view.card = .flash(title: drawn.title, symbol: drawn.symbol, good: true)
            show(view.card)
            hide(after: 0.8)
            return
        }
        drawn.leaving = true
        view.card = .formed(drawn)
        view.leave()
        view.startRipple()
        animate()
        hide(after: 0.75)
    }

    /// The drawing was taken back.
    func drop() {
        guard let view = view, case .formed = view.card else { return }
        view.card = .none
        view.needsDisplay = true
        hide(after: 0)
    }

    // MARK: Window

    private func show(_ card: Card) {
        guard config.switches.display else { return }
        hiding?.cancel()
        hiding = nil
        let panel = self.panel ?? makePanel()
        guard let view = view else { return }
        view.layoutShown = layout
        view.card = card
        let size = view.wantedSize()
        let frame = place(size)
        if panel.frame != frame { panel.setFrame(frame, display: false) }
        view.needsDisplay = true
        if !panel.isVisible || panel.alphaValue < 1 {
            if !panel.isVisible {
                panel.alphaValue = 0
                view.settle()
                panel.orderFrontRegardless()
            }
            let time = smooth ? 0.11 : 0.0
            NSAnimationContext.runAnimationGroup { context in
                context.duration = time
                panel.animator().alphaValue = 1
            }
        }
        animate()
    }

    private func hide(after seconds: Double) {
        hiding?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.settleOrHide() }
        hiding = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func settleOrHide() {
        guard let panel = panel, let view = view else { return }
        // The whole pad stays visible as long as the key is held.
        if whole && padOpen {
            view.card = .none
            view.needsDisplay = true
            return
        }
        let time = smooth ? 0.2 : 0.0
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = time
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self = self, let panel = self.panel, panel.alphaValue < 0.05 else { return }
            self.hideNow()
        })
    }

    private func hideNow() {
        ticker?.invalidate()
        ticker = nil
        view?.card = .none
        view?.finger = nil
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        // A test on somebody's Mac draws everything, but nobody has to look at it.
        let start = NSRect(x: 0, y: 0, width: 300, height: 100), style: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]
        let panel: NSPanel = PadCheck.asked
            ? GhostPanel(contentRect: start, styleMask: style, backing: .buffered, defer: false)
            : NSPanel(contentRect: start, styleMask: style, backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = DisplayView(frame: panel.contentRect(forFrameRect: panel.frame))
        view.adopt(config)
        panel.contentView = view
        self.panel = panel
        self.view = view
        return panel
    }

    private func place(_ size: NSSize) -> NSRect {
        let screen = NSScreen.screens.first { $0.frame.contains(anchor) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        var origin = NSPoint(x: area.midX - size.width / 2, y: area.minY + 8)
        switch config.look.place {
        case .bottom: break
        case .top: origin.y = area.maxY - size.height + 6
        case .pointer: origin = NSPoint(x: anchor.x - size.width / 2, y: anchor.y - size.height - 4)
        }
        origin.x = min(max(origin.x, area.minX - 10), area.maxX - size.width + 10)
        origin.y = min(max(origin.y, area.minY - 10), area.maxY - size.height + 10)
        return NSRect(x: origin.x.rounded(), y: origin.y.rounded(), width: size.width, height: size.height)
    }

    // MARK: Motion

    /// Runs only until everything has come to rest, then stops by itself.
    private func animate() {
        guard let view = view else { return }
        guard smooth else {
            view.settle()
            return
        }
        guard ticker == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            guard let self = self, let view = self.view else {
                timer.invalidate()
                return
            }
            if !view.advance() {
                timer.invalidate()
                self.ticker = nil
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }
}

/// Draws the display: a dark plate with a copper edge and a field of dots that light up.
final class DisplayView: NSView {
    var card: Card = .none
    var layoutShown = PadLayout.everywhere
    var finger: Pt?

    private let margin: CGFloat = 26
    private var config = Config()
    private var palette = Palette(Look())
    private let plate = CALayer()
    private let content = DisplayContent()
    private var shownLevel = 0.0
    private var shownSteps = 0.0
    private var shownIndex = 0.0
    private var ripple: Double?
    /// From your line to the clean drawing, and from the drawing into the app.
    private var turned = 1.0
    private var left: Double?
    private var zoneShown = Engine.Zone.none
    private var images: [String: NSImage] = [:]

    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        plate.cornerCurve = .continuous
        plate.zPosition = -1
        plate.borderWidth = 1
        plate.shadowColor = NSColor.black.cgColor
        plate.shadowOpacity = 0.5
        plate.shadowRadius = 12
        plate.shadowOffset = CGSize(width: 0, height: -4)
        layer?.addSublayer(plate)
        content.autoresizingMask = [.width, .height]
        content.frame = bounds
        content.painter = { [weak self] in self?.paint() }
        addSubview(content)
    }

    required init?(coder: NSCoder) { return nil }

    /// What was really drawn, for the check of the display.
    private(set) var drawn = (pictures: 0, level: 0.0)

    /// The view on top does all the drawing. Ask it directly: this view draws nothing itself, so macOS may
    /// answer "no" when asked whether it needs drawing, and then the display would stay at its first picture.
    override var needsDisplay: Bool {
        get { super.needsDisplay }
        set {
            super.needsDisplay = newValue
            if newValue { content.needsDisplay = true }
        }
    }

    func adopt(_ new: Config) {
        config = new
        palette = Palette(new.look)
        images = [:]
        let skin = new.skin(of: .trackpad)
        appearance = skin.appearance
        // Layers do not follow light and dark by themselves.
        effectiveAppearance.performAsCurrentDrawingAppearance {
            plate.backgroundColor = (skin.paint ?? Palette.ink.flat).withAlphaComponent(CGFloat(new.look.opacity)).cgColor
        }
        plate.borderColor = palette.warm.withAlphaComponent(0.45).cgColor
        needsDisplay = true
    }

    private var s: CGFloat { CGFloat(config.look.scale) }
    private var whole: Bool { config.look.style == .wholePad }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if config.skin(of: .trackpad).mode == .system { adopt(config) }
    }

    // MARK: Size

    func wantedSize() -> NSSize {
        var size: NSSize
        if whole {
            size = NSSize(width: 420, height: 420 / CGFloat(TouchReader.shared.aspect))
        } else {
            switch card {
            case .none: size = NSSize(width: 120, height: 44)
            case .slider: size = NSSize(width: 292, height: 70)
            case .buttons:
                let count = CGFloat(max(1, layoutShown.buttons.count))
                size = NSSize(width: max(200, count * 78 + 12), height: config.look.labels ? 74 : 58)
            case .stroke: size = NSSize(width: 230, height: 230 / CGFloat(TouchReader.shared.aspect))
            case .formed: size = NSSize(width: 230, height: 230 / CGFloat(TouchReader.shared.aspect) + 30)
            case .flash(let title, _, _):
                let width = (title as NSString).size(withAttributes: [.font: font(14, .semibold)]).width / s
                size = NSSize(width: min(420, width + 78), height: 48)
            }
        }
        size = NSSize(width: (size.width * s).rounded(), height: (size.height * s).rounded())
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Layers count from the bottom, but the margin is the same on every side.
        plate.frame = CGRect(x: margin, y: margin, width: size.width, height: size.height)
        plate.cornerRadius = min(size.height / 2, 20 * s)
        plate.shadowPath = CGPath(
            roundedRect: plate.bounds, cornerWidth: plate.cornerRadius, cornerHeight: plate.cornerRadius,
            transform: nil)
        CATransaction.commit()
        return NSSize(width: size.width + margin * 2, height: size.height + margin * 2)
    }

    private var inner: NSRect { bounds.insetBy(dx: margin, dy: margin) }

    // MARK: Motion

    func startRipple() { ripple = 0 }
    func restart() {
        turned = 0
        left = nil
    }
    func leave() { left = 0 }

    func settle() {
        shownLevel = targetLevel
        shownSteps = targetSteps
        shownIndex = targetIndex
        ripple = nil
        turned = 1
        if left != nil { left = 1 }
        needsDisplay = true
    }

    private var targetLevel: Double {
        if case .slider(_, _, _, let level, _, _) = card { return level ?? 0 }
        return shownLevel
    }

    private var targetSteps: Double {
        if case .slider(_, _, _, _, let steps, _) = card { return Double(steps) }
        return shownSteps
    }

    private var targetIndex: Double {
        if case .buttons(let index, _) = card, let index = index { return Double(index) }
        return shownIndex
    }

    /// One frame. Returns false when nothing moves any more.
    func advance() -> Bool {
        var busy = false
        func ease(_ value: inout Double, _ target: Double, _ speed: Double) {
            let gap = target - value
            if abs(gap) < 0.002 {
                value = target
            } else {
                value += gap * speed
                busy = true
            }
        }
        if case .slider(let zone, _, _, _, _, _) = card, zone != zoneShown {
            // Another edge starts at its own level. Brightness never begins where the volume was.
            zoneShown = zone
            shownLevel = targetLevel
            shownSteps = targetSteps
            needsDisplay = true
        }
        if case .formed = card {
            if turned < 1 {
                turned = min(1, turned + 1.0 / 20)
                busy = true
            }
            if let now = left, now < 1 {
                left = min(1, now + 1.0 / 34)
                busy = true
            }
        }
        let level = targetLevel, steps = targetSteps, index = targetIndex
        ease(&shownLevel, level, 0.4)
        ease(&shownSteps, steps, 0.35)
        ease(&shownIndex, index, 0.38)
        if let now = ripple {
            let next = now + 1.0 / 28
            ripple = next < 1 ? next : nil
            busy = true
        }
        if busy { needsDisplay = true }
        return busy
    }

    // MARK: Painting

    private func paint() {
        guard inner.width > 10, inner.height > 10 else { return }
        drawn = (drawn.pictures + 1, shownLevel)
        if whole {
            paintPad(inner)
            return
        }
        switch card {
        case .none: break
        case .slider(let zone, let title, let symbol, let level, let steps, let direction):
            // Seconds say more than an arrow.
            let skip = symbol == SliderKind.seek.symbol && steps != 0 ? "\(steps > 0 ? "+" : "−")\(abs(steps) * 5) s" : nil
            paintSlider(inner, zone, title, symbol, level, direction, skip)
        case .buttons(let index, let held):
            paintButtons(inner.insetBy(dx: 6 * s, dy: 6 * s), index, held)
        case .stroke(let points):
            field(inner.insetBy(dx: 12 * s, dy: 12 * s), 13 * s)
            trail(points, in: inner)
        case .formed(let drawn):
            paintFormed(inner, drawn)
        case .flash(let title, let symbol, let good):
            paintFlash(inner, title, symbol, good, dots: true)
        }
    }

    private func paintSlider(
        _ box: NSRect, _ zone: Engine.Zone, _ title: String, _ symbol: String, _ level: Double?, _ direction: Int, _ skip: String?
    ) {
        let left = box.minX + 34 * s
        icon(symbol, 18 * s, palette.hot, NSPoint(x: left, y: box.midY))
        let x = box.minX + 62 * s
        let width = box.maxX - x - 20 * s
        text(title, 12.5, .semibold, Palette.sand, NSRect(x: x, y: box.minY + 13 * s, width: width, height: 17 * s))
        let value: String
        if let level = level {
            value = "\(Int((level * 100).rounded()))"
        } else if let skip = skip {
            value = skip
        } else if direction == 0 {
            value = ""
        } else if zone == .bottom {
            value = direction > 0 ? "→" : "←"
        } else {
            value = direction > 0 ? "↑" : "↓"
        }
        text(value, 13, .bold, palette.hot,
             NSRect(x: x, y: box.minY + 12.5 * s, width: width, height: 18 * s), .right)
        meter(NSRect(x: x, y: box.minY + 40 * s, width: width, height: 14 * s), level: level)
    }

    /// Two rows of dots. Levels fill up; steps are a bright spot that travels along.
    private func meter(_ box: NSRect, level: Double?) {
        let count = 25
        let gap = box.width / CGFloat(count - 1)
        let size = min(5.2 * s, gap * 0.62)
        for i in 0..<count {
            let at = Double(i) / Double(count - 1)
            var glow = 0.0
            if level != nil {
                glow = min(1, max(0, (shownLevel - at) * Double(count - 1) + 1))
                if shownLevel <= 0.001 { glow = 0 }
            } else {
                var spot = (0.5 + shownSteps / 16).truncatingRemainder(dividingBy: 1)
                if spot < 0 { spot += 1 }
                let far = min(abs(at - spot), 1 - abs(at - spot))
                glow = max(0, 1 - far * 9)
            }
            for row in 0..<2 {
                let center = NSPoint(x: box.minX + CGFloat(i) * gap, y: box.minY + CGFloat(row) * 7.5 * s + size / 2)
                dot(center, size, glow, at)
            }
        }
    }

    private func dot(_ center: NSPoint, _ size: CGFloat, _ glow: Double, _ tone: Double) {
        let color = Palette.dot.flat.blended(withFraction: CGFloat(glow), of: palette.mix(tone)) ?? palette.hot
        color.setFill()
        let d = size * CGFloat(0.72 + 0.28 * glow)
        NSBezierPath(ovalIn: NSRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d)).fill()
    }

    private func paintButtons(_ box: NSRect, _ index: Int?, _ held: Bool) {
        let buttons = layoutShown.buttons
        guard !buttons.isEmpty else { return }
        let total = CGFloat(buttons.reduce(0) { $0 + $1.weight })
        var frames: [NSRect] = []
        var x = box.minX
        for button in buttons {
            let w = box.width * CGFloat(button.weight) / max(total, 0.001)
            frames.append(NSRect(x: x, y: box.minY, width: w, height: box.height))
            x += w
        }
        if index != nil {
            // The highlight glides from one button to the next.
            let low = min(frames.count - 1, max(0, Int(shownIndex.rounded(.down))))
            let high = min(frames.count - 1, low + 1)
            let t = CGFloat(shownIndex - Double(low))
            let a = frames[low], b = frames[high]
            let glide = NSRect(
                x: a.minX + (b.minX - a.minX) * t, y: a.minY,
                width: a.width + (b.width - a.width) * t, height: a.height).insetBy(dx: 2 * s, dy: 2 * s)
            let path = NSBezierPath(roundedRect: glide, xRadius: 14 * s, yRadius: 14 * s)
            NSGradient(starting: palette.hot, ending: palette.warm)?.draw(in: path, angle: 90)
        }
        for (i, button) in buttons.enumerated() {
            let f = frames[i]
            let on = i == index
            let action = on && held ? button.hold : button.tap
            let color = on ? Palette.ink : Palette.sand
            let labels = config.look.labels && f.height > 40 * s
            icon(action.kind.symbol, 17 * s, color, NSPoint(x: f.midX, y: f.midY - (labels ? 9 * s : 0)))
            if labels {
                text(action.title, 10, .semibold, on ? Palette.ink : Palette.muted,
                     NSRect(x: f.minX + 4 * s, y: f.maxY - 23 * s, width: f.width - 8 * s, height: 14 * s), .center)
            }
            if !button.hold.isEmpty && config.switches.holdButtons && !held {
                // A small dot says: rest here for a second action.
                dot(NSPoint(x: f.maxX - 11 * s, y: f.minY + 11 * s), 4 * s, on ? 0 : 0.7, 0.4)
            }
        }
    }

    private func paintFlash(_ box: NSRect, _ title: String, _ symbol: String, _ good: Bool, dots: Bool) {
        if dots { field(box.insetBy(dx: 10 * s, dy: 9 * s), 11 * s, quiet: true) }
        let color = good ? palette.hot : Palette.muted
        icon(symbol, 16 * s, color, NSPoint(x: box.minX + 28 * s, y: box.midY))
        text(title, 14, .semibold, good ? Palette.sand : Palette.muted,
             NSRect(x: box.minX + 50 * s, y: box.midY - 9.5 * s, width: box.width - 66 * s, height: 19 * s))
    }

    /// A field of dots. Dots close to the finger, or in the ring of a finished action, light up.
    private func field(_ box: NSRect, _ gap: CGFloat, quiet: Bool = false) {
        guard config.look.dots else { return }
        let columns = max(2, Int(box.width / gap)), rows = max(2, Int(box.height / gap))
        let dx = box.width / CGFloat(columns), dy = box.height / CGFloat(rows)
        var spot: NSPoint?
        if let finger = finger, !quiet { spot = point(finger, in: inner) }
        let reach = Double(max(inner.width, inner.height)) * 0.75
        for r in 0...rows {
            for c in 0...columns {
                let p = NSPoint(x: box.minX + CGFloat(c) * dx, y: box.minY + CGFloat(r) * dy)
                var glow = quiet ? -0.75 : -0.35
                if let spot = spot {
                    let far = Double(hypot(p.x - spot.x, p.y - spot.y) / s)
                    glow = max(glow, 1 - far / 44)
                }
                if let ripple = ripple {
                    let far = Double(hypot(p.x - inner.midX, p.y - inner.midY))
                    let ring = 1 - abs(far - ripple * reach) / (22 * Double(s))
                    glow = max(glow, ring * (1 - ripple))
                }
                if glow >= 0 {
                    dot(p, 3.4 * s, glow, glow)
                } else {
                    Palette.dot.flat.withAlphaComponent(CGFloat(1 + glow)).setFill()
                    let d = 2.2 * s
                    NSBezierPath(ovalIn: NSRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)).fill()
                }
            }
        }
    }

    private func point(_ p: Pt, in box: NSRect) -> NSPoint {
        NSPoint(x: box.minX + CGFloat(p.x) * box.width, y: box.maxY - CGFloat(p.y) * box.height)
    }

    /// The line behind the finger grows from thin and warm to thick and hot.
    private func trail(_ points: [Pt], in box: NSRect) {
        guard points.count > 1 else { return }
        for i in 1..<points.count {
            let t = Double(i) / Double(points.count - 1)
            let path = NSBezierPath()
            path.move(to: point(points[i - 1], in: box))
            path.line(to: point(points[i], in: box))
            path.lineCapStyle = .round
            path.lineWidth = (2 + 3.5 * CGFloat(t)) * s
            palette.mix(t).setStroke()
            path.stroke()
        }
        if let last = points.last {
            let p = point(last, in: box)
            Palette.sand.setFill()
            let d = 7 * s
            NSBezierPath(ovalIn: NSRect(x: p.x - d / 2, y: p.y - d / 2, width: d, height: d)).fill()
        }
    }

    /// The line glides into its clean shape. When it leaves, it folds into the middle and the app comes out of it.
    private func paintFormed(_ box: NSRect, _ drawn: Drawn) {
        let low: CGFloat = 32 * s
        let area = NSRect(x: box.minX, y: box.minY, width: box.width, height: box.height - low)
        let gone = left ?? 0
        if !whole { field(area.insetBy(dx: 12 * s, dy: 12 * s), 13 * s, quiet: true) }
        let xs = drawn.to.map { $0.x }, ys = drawn.to.map { $0.y }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return }
        let room = area.insetBy(dx: 30 * s, dy: 20 * s)
        let scale = min(room.width / CGFloat(max(x1 - x0, 0.001)), room.height / CGFloat(max(y1 - y0, 0.001)))
        let t = turned, glide = CGFloat(1 - pow(1 - t, 3))
        let fold = CGFloat(gone < 0.45 ? pow(gone / 0.45, 2) : 1)
        let points = zip(drawn.from, drawn.to).map { a, b -> NSPoint in
            let start = point(a, in: area)
            let x = area.midX + CGFloat(b.x - (x0 + x1) / 2) * scale, y = area.midY - CGFloat(b.y - (y0 + y1) / 2) * scale
            let p = NSPoint(x: start.x + (x - start.x) * glide, y: start.y + (y - start.y) * glide)
            return NSPoint(x: p.x + (area.midX - p.x) * fold, y: p.y + (area.midY - p.y) * fold)
        }
        if gone < 0.5, points.count > 1 {
            // A light runs along the line once while it forms.
            let bead = t * Double(points.count)
            for i in 1..<points.count {
                let path = NSBezierPath()
                path.move(to: points[i - 1])
                path.line(to: points[i])
                path.lineCapStyle = .round
                let near = max(0, 1 - abs(Double(i) - bead) / 7) * (t < 1 ? 1 : 0)
                path.lineWidth = (4.6 + 3 * CGFloat(near)) * s * (1 - 0.6 * fold)
                (palette.mix(Double(i) / Double(points.count)).blended(withFraction: CGFloat(near * 0.7), of: .white) ?? palette.hot).setStroke()
                path.stroke()
            }
        }
        if gone > 0.3 {
            let part = min(1, (gone - 0.3) / 0.7)
            // It springs a little past its size and comes back.
            let size = CGFloat(1 - pow(1 - part, 3) + 0.16 * sin(part * .pi)) * 58 * s
            let spot = NSRect(x: area.midX - size / 2, y: area.midY - size / 2, width: size, height: size)
            if let image = drawn.icon {
                image.draw(in: spot, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            } else {
                icon(drawn.symbol, size * 0.62, palette.hot, NSPoint(x: spot.midX, y: spot.midY))
            }
        }
        text(drawn.title, 12, .semibold, Palette.sand, NSRect(x: box.minX + 12 * s, y: box.maxY - low + 2 * s, width: box.width - 24 * s, height: 18 * s), .center)
    }

    // MARK: The whole pad

    private func paintPad(_ box: NSRect) {
        field(box.insetBy(dx: 12 * s, dy: 12 * s), 14 * s)
        let on = config.switches
        let edge = CGFloat(config.feel.edge) * box.width
        let row = CGFloat(config.feel.row) * box.height
        let hasRow = on.buttons && !layoutShown.buttons.isEmpty
        let hasBottom = on.bottomSlider && layoutShown.bottom.kind != .off
        let top = box.minY + (hasRow ? row : 0)
        let low = box.maxY

        var zoneNow = Engine.Zone.none
        var levelNow: Double?
        if case .slider(let zone, _, _, let level, _, _) = card {
            zoneNow = zone
            levelNow = level
        }
        if on.leftSlider && layoutShown.left.kind != .off {
            rail(NSRect(x: box.minX, y: top, width: edge, height: low - top), layoutShown.left,
                 zoneNow == .left, levelNow, flat: false)
        }
        if on.rightSlider && layoutShown.right.kind != .off {
            rail(NSRect(x: box.maxX - edge, y: top, width: edge, height: low - top), layoutShown.right,
                 zoneNow == .right, levelNow, flat: false)
        }
        if hasBottom {
            let l = on.leftSlider && layoutShown.left.kind != .off ? edge : 0
            let r = on.rightSlider && layoutShown.right.kind != .off ? edge : 0
            rail(NSRect(x: box.minX + l, y: box.maxY - row, width: box.width - l - r, height: row),
                 layoutShown.bottom, zoneNow == .bottom, levelNow, flat: true)
        }
        if hasRow {
            var index: Int?
            var held = false
            if case .buttons(let i, let h) = card {
                index = i
                held = h
            }
            paintButtons(NSRect(x: box.minX + 6 * s, y: box.minY + 5 * s, width: box.width - 12 * s, height: row - 5 * s),
                         index, held)
        }
        if case .stroke(let points) = card { trail(points, in: box) }
        if case .formed(let drawn) = card { paintFormed(box, drawn) }
        if case .flash(let title, let symbol, let good) = card {
            let width = min(box.width - 40 * s,
                            (title as NSString).size(withAttributes: [.font: font(14, .semibold)]).width + 78 * s)
            let pill = NSRect(x: box.midX - width / 2, y: box.midY - 22 * s, width: width, height: 44 * s)
            let path = NSBezierPath(roundedRect: pill, xRadius: 22 * s, yRadius: 22 * s)
            Palette.ink.flat.withAlphaComponent(0.92).setFill()
            path.fill()
            palette.warm.withAlphaComponent(0.5).setStroke()
            path.stroke()
            paintFlash(pill, title, symbol, good, dots: false)
        }
    }

    private func rail(_ frame: NSRect, _ slot: SliderSlot, _ active: Bool, _ level: Double?, flat: Bool) {
        let box = frame.insetBy(dx: 5 * s, dy: 5 * s)
        let path = NSBezierPath(roundedRect: box, xRadius: 13 * s, yRadius: 13 * s)
        (active ? Palette.raised : Palette.panel).flat.withAlphaComponent(0.85).setFill()
        path.fill()
        palette.warm.withAlphaComponent(active ? 0.9 : 0.28).setStroke()
        path.lineWidth = active ? 1.5 : 1
        path.stroke()
        let count = flat ? 22 : 13
        let start = flat ? box.minX + 44 * s : box.maxY - 14 * s
        let end = flat ? box.maxX - 16 * s : box.minY + 40 * s
        for i in 0..<count {
            let at = Double(i) / Double(count - 1)
            let along = start + (end - start) * CGFloat(at)
            var glow = 0.0
            if active {
                if level != nil {
                    glow = min(1, max(0, (shownLevel - at) * Double(count - 1) + 1))
                } else {
                    var spot = (0.5 + shownSteps / 12).truncatingRemainder(dividingBy: 1)
                    if spot < 0 { spot += 1 }
                    glow = max(0, 1 - abs(at - spot) * 8)
                }
            }
            dot(flat ? NSPoint(x: along, y: box.midY) : NSPoint(x: box.midX, y: along), 5 * s, glow, at)
        }
        let mark = flat ? NSPoint(x: box.minX + 22 * s, y: box.midY) : NSPoint(x: box.midX, y: box.minY + 20 * s)
        icon(slot.kind.symbol, 14 * s, active ? palette.hot : Palette.muted, mark)
    }

    // MARK: Letters and symbols

    private func font(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: size * s, weight: weight)
    }

    private func text(
        _ string: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, _ box: NSRect,
        _ align: NSTextAlignment = .left
    ) {
        guard !string.isEmpty else { return }
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byTruncatingTail
        (string as NSString).draw(in: box, withAttributes: [
            .font: font(size, weight), .foregroundColor: color, .paragraphStyle: style,
        ])
    }

    private func icon(_ name: String, _ size: CGFloat, _ color: NSColor, _ center: NSPoint) {
        let key = "\(name) \(size) \(color.hex)"
        var image = images[key]
        if image == nil {
            let look = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
            image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(look)
            images[key] = image
        }
        guard let ready = image else { return }
        let box = NSRect(
            x: center.x - ready.size.width / 2, y: center.y - ready.size.height / 2,
            width: ready.size.width, height: ready.size.height)
        ready.draw(in: box, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}

/// Sits above the plate, so the plate and its shadow never have to be drawn again.
final class DisplayContent: NSView {
    var painter: (() -> Void)?
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { painter?() }
}
