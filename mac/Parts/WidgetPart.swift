import AppKit
import SwiftUI

final class WidgetState: ObservableObject {
    @Published var item: PlacedGadget
    @Published var shown = true
    @Published var locked = false
    /// Goes up each time it lands after dragging.
    @Published var landed = 0
    init(_ item: PlacedGadget) { self.item = item }
}

/// Glass cards on the desktop, above the icons and below every window.
final class WidgetPart: NSObject, PartHost, NSWindowDelegate {
    private var panels: [String: (panel: GlassPanel, state: WidgetState)] = [:]
    private var moving: [String: DispatchWorkItem] = [:]
    private var settling = false
    static let margin: CGFloat = 14
    static let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    func apply(_ config: Config) {
        let settings = config.parts.widgets
        for (id, made) in panels where !settings.items.contains(where: { $0.id == id }) {
            close(made.panel)
            panels[id] = nil
        }
        for item in settings.items {
            let made = panels[item.id] ?? make(item)
            panels[item.id] = made
            if made.state.item != item { made.state.item = item }
            if made.state.locked != settings.locked { made.state.locked = settings.locked }
            made.panel.isMovable = !settings.locked
            made.panel.isMovableByWindowBackground = !settings.locked
            made.panel.collectionBehavior = settings.everySpace
                ? [.canJoinAllSpaces, .stationary, .ignoresCycle] : [.stationary, .ignoresCycle]
            place(made.panel, item)
        }
    }

    func stop() {
        moving.values.forEach { $0.cancel() }
        moving = [:]
        panels.values.forEach { close($0.panel) }
        panels = [:]
    }

    private func close(_ panel: GlassPanel) {
        panel.delegate = nil
        panel.orderOut(nil)
        panel.contentView = nil
    }

    private func make(_ item: PlacedGadget) -> (panel: GlassPanel, state: WidgetState) {
        let panel = GlassPanel(level: WidgetPart.level, takesKeys: true, place: .widgets)
        let state = WidgetState(item)
        panel.show(WidgetView(state: state))
        panel.identifier = NSUserInterfaceItemIdentifier(item.id)
        panel.delegate = self
        return (panel, state)
    }

    private func place(_ panel: GlassPanel, _ item: PlacedGadget) {
        guard let screen = NSScreen.first else { return }
        let m = WidgetPart.margin
        let wide = CGFloat(item.size.width) + m * 2, high = CGFloat(item.size.height) + m * 2
        // A widget saved on a larger display comes back into view.
        let x = min(max(0, CGFloat(item.x)), screen.frame.width - CGFloat(item.size.width))
        let y = min(max(0, CGFloat(item.y)), screen.frame.height - CGFloat(item.size.height))
        let frame = NSRect(x: screen.frame.minX + x - m, y: screen.frame.maxY - y - high + m, width: wide, height: high)
        settling = true
        if panel.frame != frame { panel.setFrame(frame, display: true, animate: panel.isVisible && Theme.shared.motion) }
        settling = false
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    // MARK: Moving

    func windowDidMove(_ note: Notification) {
        guard !settling, let panel = note.object as? GlassPanel, let id = panel.identifier?.rawValue else { return }
        moving[id]?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.settle(id) }
        moving[id] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func settle(_ id: String) {
        // Wait until the mouse button is up.
        guard NSEvent.pressedMouseButtons == 0 else {
            let work = DispatchWorkItem { [weak self] in self?.settle(id) }
            moving[id] = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
            return
        }
        moving[id] = nil
        guard let made = panels[id], let screen = NSScreen.first else { return }
        let m = WidgetPart.margin
        var x = made.panel.frame.minX - screen.frame.minX + m
        var y = screen.frame.maxY - made.panel.frame.maxY + m
        if Stage.shared.config.parts.widgets.snap {
            let spot = WidgetSettings.settled(
                Double(x), Double(y), made.state.item.size, snap: true, width: Double(screen.frame.width), height: Double(screen.frame.height),
                bar: Double(screen.frame.maxY - screen.visibleFrame.maxY))
            x = CGFloat(spot.x)
            y = CGFloat(spot.y)
        }
        Haptic.tap(.line)
        made.state.landed += 1
        Stage.shared.change { config in
            guard let i = config.parts.widgets.items.firstIndex(where: { $0.id == id }) else { return }
            config.parts.widgets.items[i].x = Double(x)
            config.parts.widgets.items[i].y = Double(y)
        }
    }

    func windowDidChangeOcclusionState(_ note: Notification) {
        guard let panel = note.object as? GlassPanel, let id = panel.identifier?.rawValue, let state = panels[id]?.state else { return }
        let shown = panel.occlusionState.contains(.visible)
        if state.shown != shown { state.shown = shown }
    }
}

struct WidgetView: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject var state: WidgetState

    var body: some View {
        let size = state.item.size
        GadgetCard(gadget: state.item.gadget, size: size).id(state.item.gadget)
            .environment(\.shown, state.shown)
            .frame(width: CGFloat(size.width), height: CGFloat(size.height))
            .clipShape(RoundedRectangle(cornerRadius: 26 * theme.glass.round, style: .continuous))
            .glass(round: 26, lift: 8)
            .contextMenu {
                Picker("Size", selection: Binding(get: { state.item.size }, set: { new in edit { $0.size = new } })) {
                    ForEach(GadgetSize.allCases) { Text($0.title).tag($0) }
                }
                Button(state.locked ? "Unlock Widgets" : "Lock Widgets") { Stage.shared.change { $0.parts.widgets.locked.toggle() } }
                Divider()
                Button("Remove \(state.item.gadget.title)") {
                    let id = state.item.id
                    Stage.shared.change { $0.parts.widgets.items.removeAll { $0.id == id } }
                }
                Button("Widget Settings…") { Stage.shared.openSettings() }
            }
            .pops(state.landed, 1.025)
            .arrive(0, rise: 0, from: 0.86)
            .padding(WidgetPart.margin)
    }

    private func edit(_ change: @escaping (inout PlacedGadget) -> Void) {
        let id = state.item.id
        Stage.shared.change { config in
            guard let i = config.parts.widgets.items.firstIndex(where: { $0.id == id }) else { return }
            change(&config.parts.widgets.items[i])
        }
    }
}
