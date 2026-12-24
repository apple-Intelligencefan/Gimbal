import AppKit
import ApplicationServices
import SwiftUI

/// One window of another app. Counts from the top left of the first display, like macOS does here.
struct AXWindow {
    let element: AXUIElement

    static func front() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.4)
        return window(element, kAXFocusedWindowAttribute)
    }

    static func at(_ point: CGPoint) -> AXWindow? {
        let all = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(all, 0.3)
        var found: AXUIElement?
        guard AXUIElementCopyElementAtPosition(all, Float(point.x), Float(point.y), &found) == .success, let hit = found else { return nil }
        if role(hit) == kAXWindowRole { return AXWindow(element: hit) }
        return window(hit, kAXWindowAttribute)
    }

    static func all(_ pid: pid_t) -> [AXWindow] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.4)
        var found: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &found) == .success,
              let list = found as? [AXUIElement] else { return [] }
        return list.map { AXWindow(element: $0) }.filter { !$0.isMinimized }
    }

    private static func window(_ element: AXUIElement, _ name: String) -> AXWindow? {
        var found: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &found) == .success,
              let raw = found, CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        return AXWindow(element: raw as! AXUIElement)
    }

    private static func role(_ element: AXUIElement) -> String? {
        var found: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &found)
        return found as? String
    }

    private var isMinimized: Bool {
        var found: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXMinimizedAttribute as CFString, &found)
        return found as? Bool ?? false
    }

    var title: String {
        var found: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &found)
        return found as? String ?? ""
    }

    var pid: pid_t {
        var id: pid_t = 0
        AXUIElementGetPid(element, &id)
        return id
    }

    var frame: CGRect? {
        var position: CFTypeRef?, size: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &size) == .success,
              let p = position, let s = size, CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, extent = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &point)
        AXValueGetValue(s as! AXValue, .cgSize, &extent)
        return CGRect(origin: point, size: extent)
    }

    func set(_ origin: CGPoint) {
        var value = origin
        if let ax = AXValueCreate(.cgPoint, &value) { AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, ax) }
    }

    func set(_ size: CGSize) {
        var value = size
        if let ax = AXValueCreate(.cgSize, &value) { AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, ax) }
    }

    /// Position, size, position: some apps clamp the size to where the window was.
    func set(_ frame: CGRect) {
        set(frame.origin)
        set(frame.size)
        set(frame.origin)
    }

    func same(_ other: AXWindow) -> Bool { CFEqual(element, other.element) }
}

struct DeskWindow: Codable {
    var app: String
    var title: String
    var x: Double, y: Double, w: Double, h: Double
    var frame: CGRect { CGRect(x: x, y: y, width: w, height: h) }
}

final class WindowPart: NSObject, PartHost {
    private var settings = WindowSettings()
    /// Talking to other apps can take a moment, so it never happens on the main thread.
    private let queue = DispatchQueue(label: "local.gimbal.windows", qos: .userInteractive)
    private var before: [(window: AXWindow, frame: CGRect)] = []
    private var last: (window: AXWindow, place: WindowPlace, step: Int, frame: CGRect)?
    private var turn = 0
    private let hand = WindowHand()
    private var preview: GlassPanel?
    private var grid: GlassPanel?

    func apply(_ config: Config) {
        settings = config.parts.windows
        var keys: [(keys: String, work: () -> Void)] = []
        if settings.keys {
            for place in WindowPlace.allCases {
                let text = settings.shortcut(place)
                if !text.isEmpty { keys.append((text, { [weak self] in self?.send(place) })) }
            }
        }
        if settings.grid { keys.append(("ctrl+alt+space", { [weak self] in self?.toggleGrid() })) }
        if settings.strip { keys.append(("ctrl+alt+b", { [weak self] in self?.strip() })) }
        if settings.desks {
            for n in 1...4 {
                keys.append(("ctrl+alt+\(n)", { [weak self] in self?.openDesk(n) }))
                keys.append(("ctrl+alt+shift+\(n)", { [weak self] in self?.saveDesk(n) }))
            }
        }
        HotKeys.shared.set("windows", keys)
        hand.part = self
        hand.edges = settings.drag
        hand.anywhere = settings.anywhere
        if settings.drag || settings.anywhere { hand.start() } else { hand.stop() }
    }

    func stop() {
        HotKeys.shared.clear("windows")
        hand.stop()
        showPreview(nil)
        closeGrid()
    }

    // MARK: Places

    /// The free part of a display, in the same coordinates as the windows.
    static func area(_ screen: NSScreen) -> CGRect {
        guard let first = NSScreen.first else { return .zero }
        var free = screen.visibleFrame
        if screen == first {
            let dock = Stage.shared.isRunning(.dock) ? Stage.shared.dock.reserved : 0
            let bottom = max(free.minY, screen.frame.minY + dock)
            free = NSRect(x: free.minX, y: bottom, width: free.width, height: free.maxY - bottom)
        }
        return CGRect(x: free.minX, y: first.frame.maxY - free.maxY, width: free.width, height: free.height)
    }

    static func screen(for frame: CGRect) -> NSScreen? {
        guard let first = NSScreen.first else { return nil }
        return NSScreen.under(NSPoint(x: frame.midX, y: first.frame.maxY - frame.midY))
    }

    /// The gap is the same between windows and along the edges.
    static func rect(_ unit: (x: Double, y: Double, w: Double, h: Double), _ area: CGRect, gap: CGFloat) -> CGRect {
        let inner = area.insetBy(dx: gap / 2, dy: gap / 2)
        return CGRect(
            x: inner.minX + CGFloat(unit.x) * inner.width, y: inner.minY + CGFloat(unit.y) * inner.height,
            width: CGFloat(unit.w) * inner.width, height: CGFloat(unit.h) * inner.height).insetBy(dx: gap / 2, dy: gap / 2).integral
    }

    private func target(_ place: WindowPlace, _ now: CGRect, _ screen: NSScreen, _ window: AXWindow) -> CGRect? {
        let area = WindowPart.area(screen), gap = CGFloat(settings.gap)
        if let unit = place.unit { return WindowPart.rect(unit, area, gap: gap) }
        let inner = area.insetBy(dx: gap, dy: gap)
        switch place {
        case .tall: return CGRect(x: now.minX, y: inner.minY, width: now.width, height: inner.height)
        case .wide: return CGRect(x: inner.minX, y: now.minY, width: inner.width, height: now.height)
        case .center:
            return CGRect(x: area.midX - now.width / 2, y: area.midY - now.height / 2, width: now.width, height: now.height).integral
        case .larger, .smaller:
            let by: CGFloat = place == .larger ? -0.05 : 0.05
            let new = now.insetBy(dx: area.width * by, dy: area.height * by)
            return new.width < 240 || new.height < 160 ? nil : new.intersection(inner).integral
        case .restore: return before.first { $0.window.same(window) }?.frame
        case .nextDisplay, .previousDisplay:
            let all = NSScreen.screens
            guard all.count > 1, let at = all.firstIndex(of: screen) else { return nil }
            let there = WindowPart.area(all[(at + (place == .nextDisplay ? 1 : all.count - 1)) % all.count])
            return CGRect(
                x: there.minX + (now.minX - area.minX) / area.width * there.width,
                y: there.minY + (now.minY - area.minY) / area.height * there.height,
                width: now.width / area.width * there.width, height: now.height / area.height * there.height).integral
        default: return nil
        }
    }

    func send(_ place: WindowPlace, _ given: AXWindow? = nil) {
        guard let window = given ?? AXWindow.front(), let now = window.frame, let screen = WindowPart.screen(for: now) else {
            if !AXIsProcessTrusted() { Stage.shared.sign("hand.raised.fill", "Allow Accessibility", "To move windows") }
            return
        }
        var step = 0
        let cycle = place.cycle
        // Pressing the same shortcut again goes on to the next size, as long as you did not move the window.
        if settings.cycle, given == nil, let last = last, last.window.same(window), last.place == place, near(last.frame, now) {
            step = (last.step + 1) % cycle.count
        }
        guard let goal = target(cycle[step], now, screen, window) else { return }
        if place != .restore && !before.contains(where: { $0.window.same(window) }) {
            before.append((window, now))
            if before.count > 60 { before.removeFirst() }
        }
        if place == .restore { before.removeAll { $0.window.same(window) } }
        last = (window, place, step, goal)
        glide(window, from: now, to: goal)
    }

    private func near(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 24 && abs(a.minY - b.minY) < 24 && abs(a.width - b.width) < 60 && abs(a.height - b.height) < 60
    }

    /// Slides the window there in a sixth of a second, or jumps when you like that better.
    func glide(_ window: AXWindow, from: CGRect, to: CGRect) {
        turn += 1
        let mine = turn
        let smooth = settings.glide && Theme.shared.motion
        queue.async { [weak self] in
            if smooth {
                let start = Date(), length = 0.17
                while true {
                    let t = Date().timeIntervalSince(start) / length
                    // A newer move, or an app that is slow to answer, ends the slide.
                    guard t < 1, self?.turn == mine else { break }
                    let e = CGFloat(1 - pow(1 - t, 3))
                    window.set(CGPoint(x: from.minX + (to.minX - from.minX) * e, y: from.minY + (to.minY - from.minY) * e))
                    window.set(CGSize(width: from.width + (to.width - from.width) * e, height: from.height + (to.height - from.height) * e))
                    usleep(9000)
                }
            }
            if self?.turn == mine { window.set(to) }
        }
    }

    // MARK: Dragging

    func edge(at point: CGPoint) -> (place: WindowPlace, screen: NSScreen)? {
        guard let first = NSScreen.first else { return nil }
        let spot = NSPoint(x: point.x, y: first.frame.maxY - point.y)
        guard let screen = NSScreen.screens.first(where: { $0.frame.insetBy(dx: -1, dy: -1).contains(spot) }) else { return nil }
        let box = screen.frame, near: CGFloat = 5, corner: CGFloat = 130
        let left = spot.x - box.minX < near, right = box.maxX - spot.x < near
        let top = box.maxY - spot.y < near, bottom = spot.y - box.minY < near
        let high = box.maxY - spot.y < corner, low = spot.y - box.minY < corner
        if left { return (high ? .topLeft : (low ? .bottomLeft : .left), screen) }
        if right { return (high ? .topRight : (low ? .bottomRight : .right), screen) }
        let part = (spot.x - box.minX) / box.width
        if top { return (part < 0.15 ? .topLeft : (part > 0.85 ? .topRight : .fill), screen) }
        if bottom { return (part < 1 / 3 ? .firstThird : (part > 2 / 3 ? .lastThird : .middleThird), screen) }
        return nil
    }

    func showPreview(_ edge: (place: WindowPlace, screen: NSScreen)?) {
        guard settings.preview, let edge = edge, let unit = edge.place.unit, let first = NSScreen.first else {
            preview?.leave()
            preview = nil
            return
        }
        Haptic.tap(.line)
        let area = WindowPart.rect(unit, WindowPart.area(edge.screen), gap: CGFloat(settings.gap))
        let frame = NSRect(x: area.minX, y: first.frame.maxY - area.maxY, width: area.width, height: area.height)
        if let panel = preview {
            if panel.frame != frame { panel.setFrame(frame, display: true, animate: Theme.shared.motion) }
            return
        }
        let panel = GlassPanel(level: NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1), place: .windows)
        panel.ignoresMouseEvents = true
        panel.show(PreviewView().arrive(0, rise: 0, from: 0.9))
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        preview = panel
    }

    func dropped(_ window: AXWindow, on edge: (place: WindowPlace, screen: NSScreen)?, from: CGRect?) {
        showPreview(nil)
        if edge != nil { Haptic.tap(.done) }
        guard let edge = edge, let unit = edge.place.unit, let now = window.frame else { return }
        if let from = from, !before.contains(where: { $0.window.same(window) }) { before.append((window, from)) }
        glide(window, from: now, to: WindowPart.rect(unit, WindowPart.area(edge.screen), gap: CGFloat(settings.gap)))
    }

    // MARK: Grid

    private func toggleGrid() {
        if grid != nil {
            closeGrid()
            return
        }
        guard let window = AXWindow.front(), let now = window.frame, let screen = WindowPart.screen(for: now) else { return }
        let panel = GlassPanel(level: .popUpMenu, takesKeys: true, place: .windows)
        panel.onEscape = { [weak self] in self?.closeGrid() }
        panel.show(PopIn(above: false) { GridView(title: window.title) { [weak self] unit in
            guard let self = self else { return }
            self.closeGrid()
            guard let unit = unit else { return }
            if !self.before.contains(where: { $0.window.same(window) }) { self.before.append((window, now)) }
            self.glide(window, from: now, to: WindowPart.rect(unit, WindowPart.area(screen), gap: CGFloat(self.settings.gap)))
        } }.padding(24))
        let size = NSSize(width: 408, height: 326)
        panel.setFrame(NSRect(
            x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2, width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        panel.makeKey()
        grid = panel
    }

    private func closeGrid() {
        grid?.leave()
        grid = nil
    }

    // MARK: Two windows and desks

    private struct Seen {
        let pid: pid_t
        let frame: CGRect
    }

    /// Normal windows on the screen, the front one first.
    private func visible() -> [Seen] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard info[kCGWindowLayer as String] as? Int == 0, let pid = info[kCGWindowOwnerPID as String] as? Int32,
                  let box = info[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: box),
                  frame.width > 120, frame.height > 100 else { return nil }
            return Seen(pid: pid, frame: frame)
        }
    }

    private func window(_ seen: Seen) -> AXWindow? {
        AXWindow.all(seen.pid).first { window in window.frame.map { near($0, seen.frame) } ?? false }
    }

    /// The front window becomes a strip on the right, and the window behind it gets the rest.
    private func strip() {
        guard let front = AXWindow.front(), let now = front.frame, let screen = WindowPart.screen(for: now) else { return }
        let area = WindowPart.area(screen), gap = CGFloat(settings.gap)
        let other = visible().first { !near($0.frame, now) }.flatMap { window($0) }
        let plan: [(AXWindow?, (x: Double, y: Double, w: Double, h: Double))] = [
            (front, (x: 0.74, y: 0, w: 0.26, h: 1)), (other, (x: 0, y: 0, w: 0.74, h: 1)),
        ]
        for (window, unit) in plan {
            guard let window = window, let frame = window.frame else { continue }
            if !before.contains(where: { $0.window.same(window) }) { before.append((window, frame)) }
            let goal = WindowPart.rect(unit, area, gap: gap)
            queue.async { window.set(goal) }
        }
    }

    private var desks: [String: [DeskWindow]] {
        (try? Data(contentsOf: Store.shared("desks.json"))).flatMap { try? JSONDecoder().decode([String: [DeskWindow]].self, from: $0) } ?? [:]
    }

    private func saveDesk(_ n: Int) {
        var out: [DeskWindow] = []
        for seen in visible() {
            guard let app = NSRunningApplication(processIdentifier: seen.pid)?.bundleIdentifier, let window = window(seen) else { continue }
            out.append(DeskWindow(app: app, title: window.title, x: seen.frame.minX, y: seen.frame.minY, w: seen.frame.width, h: seen.frame.height))
        }
        var all = desks
        all["\(n)"] = out
        let saved = (try? Store.encode(all).write(to: Store.shared("desks.json"), options: .atomic)) != nil
        Stage.shared.sign("square.grid.3x1.below.line.grid.1x2.fill", saved ? "Desk \(n) Saved" : "Not Saved", "\(out.count) Windows")
    }

    private func openDesk(_ n: Int) {
        guard let desk = desks["\(n)"], !desk.isEmpty else {
            Stage.shared.sign("square.dashed", "Desk \(n) Is Empty", "⌃⌥⇧\(n) saves it")
            return
        }
        for (app, wanted) in Dictionary(grouping: desk, by: { $0.app }) {
            guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: app).first else {
                AppIcon.open(app)
                continue
            }
            var windows = AXWindow.all(running.processIdentifier)
            for want in wanted {
                // The same title first, otherwise simply the next window of that app.
                guard let at = windows.firstIndex(where: { $0.title == want.title }) ?? windows.indices.first else { break }
                let window = windows.remove(at: at)
                queue.async { window.set(want.frame) }
            }
        }
        Stage.shared.sign("square.grid.3x1.below.line.grid.1x2.fill", "Desk \(n)")
    }
}

/// Follows the mouse for edge snapping, and for moving a window from anywhere with ⌃⌥.
final class WindowHand {
    weak var part: WindowPart?
    var edges = true
    var anywhere = true

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private let queue = DispatchQueue(label: "local.gimbal.hand", qos: .userInteractive)
    private var held: (window: AXWindow, frame: CGRect, start: CGPoint, resize: Bool)?
    private var holding = false
    private var newest = CGPoint.zero
    private var busy = false
    private var down = CGPoint.zero
    private var dragged: (window: AXWindow, frame: CGRect)?
    private var asked = false
    private var edge: (place: WindowPlace, screen: NSScreen)?
    private let lock = NSLock()

    func start() {
        guard tap == nil else { return }
        let kinds: [CGEventType] = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown, .rightMouseDragged, .rightMouseUp]
        let mask = kinds.reduce(CGEventMask(0)) { $0 | CGEventMask(1) << CGEventMask($1.rawValue) }
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, info in
                guard let info = info else { return Unmanaged.passUnretained(event) }
                let me = Unmanaged<WindowHand>.fromOpaque(info).takeUnretainedValue()
                return me.took(type, event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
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
        forget()
    }

    private func forget() {
        holding = false
        held = nil
        dragged = nil
        asked = false
        edge = nil
    }

    private func took(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let point = event.location
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // Without the permission macOS would switch it off again at once, without end.
            if let tap = tap, AXIsProcessTrusted(), !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            forget()
        case .leftMouseDown, .rightMouseDown:
            forget()
            down = point
            let flags = event.flags.intersection([.maskControl, .maskAlternate, .maskShift, .maskCommand])
            guard anywhere, flags == [.maskControl, .maskAlternate] else { return false }
            holding = true
            newest = point
            let resize = type == .rightMouseDown
            queue.async { [weak self] in
                guard let window = AXWindow.at(point), let frame = window.frame else { return }
                DispatchQueue.main.async { if self?.holding == true { self?.held = (window, frame, point, resize) } }
            }
            return true
        case .leftMouseDragged, .rightMouseDragged:
            if holding {
                follow(point)
                return true
            }
            if edges && type == .leftMouseDragged { watch(point) }
        case .leftMouseUp, .rightMouseUp:
            defer { forget() }
            if holding {
                if let held = held, !held.resize, let edge = edge { part?.dropped(held.window, on: edge, from: held.frame) } else { part?.showPreview(nil) }
                return true
            }
            if let dragged = dragged, let edge = edge {
                let from = dragged.frame, window = dragged.window
                // The app finishes its own drag first.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in self?.part?.dropped(window, on: edge, from: from) }
            } else if edge != nil {
                part?.showPreview(nil)
            }
        default: break
        }
        return false
    }

    private func follow(_ point: CGPoint) {
        newest = point
        guard let held = held else { return }
        if !held.resize && edges { change(part?.edge(at: point)) }
        guard !busy else { return }
        busy = true
        queue.async { [weak self] in
            guard let self = self else { return }
            let dx = self.newest.x - held.start.x, dy = self.newest.y - held.start.y
            if held.resize {
                held.window.set(CGSize(width: max(200, held.frame.width + dx), height: max(140, held.frame.height + dy)))
            } else {
                held.window.set(CGPoint(x: held.frame.minX + dx, y: held.frame.minY + dy))
            }
            DispatchQueue.main.async { self.busy = false }
        }
    }

    /// Only asks which window you hold once the pointer really reaches an edge.
    private func watch(_ point: CGPoint) {
        let new = part?.edge(at: point)
        guard new != nil || edge != nil else { return }
        if new == nil {
            change(nil)
            return
        }
        if dragged != nil {
            change(new)
            return
        }
        guard !asked else { return }
        asked = true
        let start = down
        queue.async { [weak self] in
            guard let window = AXWindow.front(), let frame = window.frame else { return }
            // The pointer has to be in the title bar, or this drag is about something else.
            let bar = CGRect(x: frame.minX, y: frame.minY - 4, width: frame.width, height: 90)
            guard bar.contains(point) || bar.insetBy(dx: -30, dy: -30).contains(point) else { return }
            usleep(30_000)
            let moved = CGPoint(x: frame.minX - (point.x - start.x), y: frame.minY - (point.y - start.y))
            // It started somewhere else, so the window itself is moving and not a selection or a file.
            guard abs(point.x - start.x) + abs(point.y - start.y) > 12 else { return }
            DispatchQueue.main.async {
                guard let self = self, NSEvent.pressedMouseButtons & 1 == 1 else { return }
                self.verify(window, now: frame, was: CGRect(origin: moved, size: frame.size), pointer: point)
            }
        }
    }

    /// The window has to follow the pointer. A second look a moment later proves it.
    private func verify(_ window: AXWindow, now: CGRect, was: CGRect, pointer: CGPoint) {
        let hold = CGPoint(x: pointer.x - now.minX, y: pointer.y - now.minY)
        let start = CGPoint(x: down.x - was.minX, y: down.y - was.minY)
        guard abs(hold.x - start.x) < 40, abs(hold.y - start.y) < 40 else { return }
        dragged = (window, was)
        change(part?.edge(at: pointer))
    }

    private func change(_ new: (place: WindowPlace, screen: NSScreen)?) {
        if new?.place == edge?.place && new?.screen == edge?.screen { return }
        edge = new
        part?.showPreview(new)
    }
}

struct PreviewView: View {
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        Color.clear.glass(round: 16)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(theme.hot.opacity(0.8), lineWidth: 2))
    }
}

/// Drag over the dots to give the window exactly that place.
struct GridView: View {
    @ObservedObject private var theme = Theme.shared
    @State private var from: (Int, Int)?
    @State private var to: (Int, Int)?
    let title: String
    let done: ((x: Double, y: Double, w: Double, h: Double)?) -> Void
    private static let columns = 12, rows = 8

    /// The dot under the pointer, as one number.
    private var under: Int {
        guard let to = to else { return -1 }
        return to.0 * 100 + to.1
    }

    private var chosen: (x: ClosedRange<Int>, y: ClosedRange<Int>)? {
        guard let a = from, let b = to else { return nil }
        return (min(a.0, b.0)...max(a.0, b.0), min(a.1, b.1)...max(a.1, b.1))
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(title.isEmpty ? "Drag A Place" : title).loud(13).lineLimit(1)
            GeometryReader { box in
                let w = box.size.width / CGFloat(GridView.columns), h = box.size.height / CGFloat(GridView.rows)
                Canvas { context, _ in
                    for x in 0..<GridView.columns {
                        for y in 0..<GridView.rows {
                            let on = chosen.map { $0.x.contains(x) && $0.y.contains(y) } ?? false
                            let d = min(w, h) * (on ? 0.86 : 0.42)
                            let spot = CGRect(x: (CGFloat(x) + 0.5) * w - d / 2, y: (CGFloat(y) + 0.5) * h - d / 2, width: d, height: d)
                            context.fill(Path(ellipseIn: spot), with: .color(on ? theme.hot : Ink.veil.opacity(0.22)))
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        func cell(_ p: CGPoint) -> (Int, Int) {
                            (min(GridView.columns - 1, max(0, Int(p.x / w))), min(GridView.rows - 1, max(0, Int(p.y / h))))
                        }
                        from = cell(drag.startLocation)
                        to = cell(drag.location)
                    }
                    .onEnded { _ in
                        guard let place = chosen else { return }
                        let c = Double(GridView.columns), r = Double(GridView.rows)
                        done((x: Double(place.x.lowerBound) / c, y: Double(place.y.lowerBound) / r, w: Double(place.x.count) / c, h: Double(place.y.count) / r))
                    })
            }
        }
        .padding(18)
        .glass(round: 26, strong: true, lift: 14)
        .ticks(under)
    }
}
