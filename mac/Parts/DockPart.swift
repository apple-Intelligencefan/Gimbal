import AppKit
import Combine
import SwiftUI

/// Everything the Dock shows, and what happens when you press it.
final class DockModel: ObservableObject {
    struct Tile: Identifiable, Equatable {
        enum Kind: Equatable { case app(String), gadget(Gadget), downloads, trash }
        let kind: Kind
        var running = false
        var pinned = true

        var id: String {
            switch kind {
            case .app(let id): return "app-" + id
            case .gadget(let gadget): return "gadget-" + gadget.rawValue
            case .downloads: return "downloads"
            case .trash: return "trash"
            }
        }
    }

    @Published var settings = DockSettings()
    @Published var groups: [[Tile]] = []
    @Published var hidden = false
    @Published var pointer: CGFloat?
    @Published var hovered: String?
    @Published var front: String?
    @Published var trashFull = false
    var width: CGFloat = 0

    func refresh() {
        let mine = [GB.agentID, GB.settingsID, GB.partsID]
        let open = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            .compactMap { $0.bundleIdentifier }.filter { !mine.contains($0) }
        var pinned = settings.apps.isEmpty ? ["com.apple.finder"] + AppleDock.apps : settings.apps
        var seen = Set<String>()
        pinned = pinned.filter { seen.insert($0).inserted && AppIcon.url($0) != nil }
        var apps = pinned.map { Tile(kind: .app($0), running: open.contains($0)) }
        if settings.openApps {
            apps += open.filter { seen.insert($0).inserted }.map { Tile(kind: .app($0), running: true, pinned: false) }
        }
        let gadgets = settings.gadgets.map { Tile(kind: .gadget($0)) }
        var end: [Tile] = []
        if settings.downloads { end.append(Tile(kind: .downloads)) }
        if settings.trash { end.append(Tile(kind: .trash)) }
        let new = [apps, gadgets, end].filter { !$0.isEmpty }
        if new != groups { groups = new }
        front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    func look() {
        let trash = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: trash.path)) ?? []
        let full = names.contains { $0 != ".DS_Store" }
        if trashFull != full { trashFull = full }
    }

    // MARK: Sizes

    /// The size you chose, or smaller when there is so much in the Dock that it would not fit on the screen.
    var size: CGFloat {
        let wish = CGFloat(settings.size)
        guard width > 0 else { return wish }
        var units: CGFloat = 0, room = width - 110
        for (i, group) in groups.enumerated() {
            if i > 0 { room -= DockModel.split * 2 }
            room -= DockModel.gap * CGFloat(max(0, group.count - 1))
            for tile in group { if case .gadget = tile.kind { units += 2.1 } else { units += 1 } }
        }
        return units > 0 ? min(wish, max(20, (room / units).rounded(.down))) : wish
    }
    static let gap: CGFloat = 7
    static let split: CGFloat = 12

    func plainWidth(_ tile: Tile) -> CGFloat {
        if case .gadget = tile.kind { return size * 2.1 }
        return size
    }

    /// The middle of every tile when nothing is magnified. Working from these keeps the wave steady.
    func centers() -> [String: CGFloat] {
        var out: [String: CGFloat] = [:]
        var x: CGFloat = 0
        for (i, group) in groups.enumerated() {
            if i > 0 { x += DockModel.split * 2 }
            for (k, tile) in group.enumerated() {
                if k > 0 { x += DockModel.gap }
                let w = plainWidth(tile)
                out[tile.id] = x + w / 2
                x += w
            }
        }
        let start: CGFloat
        switch settings.align {
        case .left: start = 40
        case .center: start = (width - x) / 2
        case .right: start = width - x - 40
        }
        return out.mapValues { $0 + start }
    }

    func scale(_ center: CGFloat) -> CGFloat {
        guard settings.hover == .grow, let pointer = pointer, Theme.shared.motion else { return 1 }
        let far = min(1, abs(pointer - center) / (size * 2.6))
        let wave = (1 + cos(far * .pi)) / 2
        return 1 + 0.55 * wave
    }
}

final class DockPart: NSObject, PartHost {
    let model = DockModel()
    private var panel: GlassPanel?
    private var edge: NSPanel?
    private var watches: [NSObjectProtocol] = []
    private var monitors: [Any] = []
    private var checking: DispatchWorkItem?
    private var scrolled: CGFloat = 0
    private var inside = false

    /// Room that windows should leave free at the bottom.
    var reserved: CGFloat {
        panel != nil && model.settings.hiding == .never ? model.size + 34 : 0
    }

    func apply(_ config: Config) {
        let new = config.parts.dock
        if model.settings != new { model.settings = new }
        let leaving = new.hideApple && AppleDock.hide()
        if !new.hideApple { AppleDock.restore() }
        if panel == nil { start() }
        model.refresh()
        model.look()
        if leaving && panel?.isVisible != true {
            // Apple's Dock first slides away. Two Docks on top of each other never look good.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
                self?.place()
                self?.check()
            }
            return
        }
        place()
        check()
    }

    private func start() {
        // It comes up from below the first time, like it does after hiding.
        model.hidden = true
        let new = GlassPanel(level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow))), place: .dock)
        new.show(DockView(model: model, part: self))
        panel = new

        // A strip at the bottom of the screen that brings a hidden Dock back. It costs nothing while you do not touch it.
        let strip = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        strip.isOpaque = false
        strip.backgroundColor = .clear
        strip.hasShadow = false
        strip.level = new.level
        strip.hidesOnDeactivate = false
        strip.isReleasedWhenClosed = false
        strip.collectionBehavior = new.collectionBehavior
        strip.ignoresMouseEvents = false
        let sensor = EdgeSensor()
        sensor.entered = { [weak self] in self?.reveal() }
        strip.contentView = sensor
        edge = strip

        let space = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didActivateApplicationNotification, NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification,
        ] {
            watches.append(space.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.model.refresh()
                self?.model.look()
                self?.checkSoon()
            })
        }
        // A window was moved or closed, so the Dock may be free again.
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp], handler: { [weak self] _ in self?.checkSoon() }) {
            monitors.append(monitor)
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel], handler: { [weak self] event in
            self?.scroll(event) == true ? nil : event
        }) { monitors.append(monitor) }
    }

    func stop() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        watches.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        watches = []
        checking?.cancel()
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
        edge?.orderOut(nil)
        edge = nil
        AppleDock.restore()
    }

    private func place() {
        guard let screen = NSScreen.first, let panel = panel else { return }
        model.width = screen.frame.width
        let high = CGFloat(model.settings.size) * 1.6 + 66
        // When you keep Apple's Dock, Gimbal's stands above it and not on top of it.
        let floor = model.settings.hideApple ? screen.frame.minY : max(screen.frame.minY, screen.visibleFrame.minY)
        panel.setFrame(NSRect(x: screen.frame.minX, y: floor, width: screen.frame.width, height: high), display: true)
        panel.orderFrontRegardless()
        edge?.setFrame(NSRect(x: screen.frame.minX, y: screen.frame.minY, width: screen.frame.width, height: 2), display: true)
    }

    // MARK: Hiding

    private func checkSoon() {
        checking?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            if self.model.settings.hideApple { AppleDock.hide() }
            self.check()
        }
        checking = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func check() {
        guard panel != nil else { return }
        let hide: Bool
        switch model.settings.hiding {
        case .never: hide = false
        case .always: hide = !inside
        case .smart: hide = !inside && isCovered()
        }
        if model.hidden != hide { withAnimation(Theme.shared.spring) { model.hidden = hide } }
        if hide { edge?.orderFrontRegardless() } else { edge?.orderOut(nil) }
    }

    /// Looks whether a normal window touches the place of the Dock. This needs no permission.
    private func isCovered() -> Bool {
        guard let screen = NSScreen.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let centers = model.centers().values
        guard let left = centers.min(), let right = centers.max() else { return false }
        let top = screen.frame.height - model.size - 30
        let place = CGRect(x: left - model.size, y: top, width: right - left + model.size * 2, height: model.size + 30)
        for window in list {
            guard window[kCGWindowLayer as String] as? Int == 0, let box = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: box), frame.width > 80, frame.height > 80 else { continue }
            if frame.intersects(place) { return true }
        }
        return false
    }

    func reveal() {
        guard model.hidden else { return }
        inside = true
        withAnimation(Theme.shared.spring) { model.hidden = false }
        edge?.orderOut(nil)
        // When the pointer only brushed the edge, it goes away again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self, self.model.pointer == nil else { return }
            self.inside = false
            self.check()
        }
    }

    func pointer(at x: CGFloat?) {
        inside = x != nil
        withAnimation(x == nil || model.pointer == nil ? Theme.shared.spring : nil) { model.pointer = x }
        if x == nil {
            model.hovered = nil
            checkSoon()
        } else {
            checking?.cancel()
        }
    }

    // MARK: Pressing

    func press(_ tile: DockModel.Tile, _ spot: Spot) {
        Haptic.tap()
        CardPopup.shared.closeIfOther(tile.id)
        switch tile.kind {
        case .app(let id):
            AppIcon.open(id)
        case .gadget(let gadget):
            if !GadgetAct.click(gadget) { card(tile, spot) }
        case .downloads:
            card(tile, spot)
        case .trash:
            NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash"))
        }
    }

    func card(_ tile: DockModel.Tile, _ spot: Spot) {
        guard let rect = spot.rect else { return }
        switch tile.kind {
        case .gadget(let gadget): CardPopup.shared.toggle(gadget, at: rect, above: true, place: .dock)
        case .downloads:
            CardPopup.shared.toggle("downloads", size: CGSize(width: 344, height: 344), at: rect, above: true, place: .dock) { DownloadsCard() }
        default: break
        }
    }

    private func scroll(_ event: NSEvent) -> Bool {
        guard model.settings.scrollGadgets, event.window === panel, let hovered = model.hovered,
              let tile = model.groups.joined().first(where: { $0.id == hovered }), case .gadget(let gadget) = tile.kind else { return false }
        if event.phase == .began { scrolled = 0 }
        scrolled += event.scrollingDeltaY * (event.isDirectionInvertedFromDevice ? -1 : 1) * (event.hasPreciseScrollingDeltas ? 1 : 12)
        let steps = Int(scrolled / 12)
        guard steps != 0 else { return true }
        scrolled -= CGFloat(steps) * 12
        return GadgetAct.scroll(gadget, steps: steps)
    }

    func drop(_ urls: [URL], on tile: DockModel.Tile) {
        Haptic.tap(.done)
        switch tile.kind {
        case .app(let id):
            guard let app = AppIcon.url(id) else { return }
            NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        case .trash:
            // To the Trash, never gone for good.
            NSWorkspace.shared.recycle(urls) { [weak self] _, _ in
                DispatchQueue.main.async { self?.model.look() }
            }
        case .gadget(.shelf): Hub.shared.shelve(urls)
        default: break
        }
    }

    func pin(_ id: String, _ on: Bool) {
        let now = model.groups.joined().compactMap { tile -> String? in
            if case .app(let app) = tile.kind, tile.pinned { return app }
            return nil
        }
        Stage.shared.change { config in
            var apps = now
            if on { apps.append(id) } else { apps.removeAll { $0 == id } }
            config.parts.dock.apps = apps
        }
    }
}

extension CardPopup {
    func closeIfOther(_ name: String) {
        guard let now = open, "gadget-" + now != name, now != name else { return }
        close()
    }
}

/// Notices the pointer at the edge of the screen.
final class EdgeSensor: NSView {
    var entered: (() -> Void)?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { entered?() }
}

struct DockView: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject var model: DockModel
    let part: DockPart

    var body: some View {
        let centers = model.centers()
        ZStack(alignment: edge) {
            Color.clear
            Group {
                if model.settings.pieces {
                    HStack(alignment: .bottom, spacing: DockModel.split) {
                        ForEach(Array(model.groups.enumerated()), id: \.offset) { _, group in
                            row(group, centers).glass(round: model.size * 0.42, lift: 9)
                        }
                    }
                } else {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(model.groups.enumerated()), id: \.offset) { i, group in
                            if i > 0 {
                                Capsule(style: .circular).fill(Ink.veil.opacity(0.2)).frame(width: 1.5, height: model.size * 0.62).padding(.bottom, model.size * 0.3)
                            }
                            row(group, centers)
                        }
                    }
                    .glass(round: model.size * 0.42, lift: 9)
                }
            }
            .padding(.bottom, 8).padding(.horizontal, 30)
            .offset(y: model.hidden ? model.size * 2 : 0)
            .opacity(model.hidden ? 0 : 1)
            .onContinuousHover(coordinateSpace: .named("dock")) { phase in
                switch phase {
                case .active(let p): part.pointer(at: p.x)
                case .ended: part.pointer(at: nil)
                }
            }
        }
        .coordinateSpace(name: "dock")
        .ignoresSafeArea()
    }

    private var edge: Alignment {
        switch model.settings.align {
        case .left: return .bottomLeading
        case .center: return .bottom
        case .right: return .bottomTrailing
        }
    }

    private func row(_ group: [DockModel.Tile], _ centers: [String: CGFloat]) -> some View {
        HStack(alignment: .bottom, spacing: DockModel.gap) {
            ForEach(group) { tile in
                DockTile(model: model, part: part, tile: tile, scale: model.scale(centers[tile.id] ?? 0))
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 9).padding(.top, 8).padding(.bottom, 11)
        .animation(theme.spring, value: group)
    }
}

struct DockTile: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject var model: DockModel
    let part: DockPart
    let tile: DockModel.Tile
    let scale: CGFloat
    @State private var spot = Spot()
    @State private var target = false
    @State private var pressed = false
    @State private var hop: CGFloat = 0

    private var size: CGFloat { model.size }
    private var hovering: Bool { model.hovered == tile.id }
    private var raised: CGFloat {
        let rise: CGFloat = model.settings.hover == .rise && hovering ? size * 0.16 : 0
        return rise + hop
    }

    var body: some View {
        face
            .frame(width: model.plainWidth(tile) * (isGadget ? 1 : scale), height: size * (isGadget ? 1 : scale))
            .scaleEffect(pressed ? 0.9 : (target ? 1.12 : 1), anchor: .bottom)
            .offset(y: -raised)
            .overlay(alignment: .bottom) { if tile.running && model.settings.openDots { mark } }
            .overlay(alignment: .top) { if hovering && model.settings.names && !isGadget { label } }
            .background(SpotReader(spot: spot))
            .contentShape(Rectangle())
            .onHover { over in if over { model.hovered = tile.id } else if hovering { model.hovered = nil } }
            .onTapGesture {
                leap()
                part.press(tile, spot)
            }
            .onLongPressGesture(minimumDuration: 0.4, pressing: { now in withAnimation(theme.quick) { pressed = now } }, perform: { part.card(tile, spot) })
            .contextMenu { menu }
            .onDrop(of: [.fileURL], isTargeted: $target) { Drops.files($0) { part.drop($0, on: tile) } }
            .onChange(of: target) { over in if over { Haptic.tap(.line) } }
            // It is open now, so it says hello.
            .onChange(of: tile.running) { now in if now { leap(0.16) } }
            .animation(theme.bouncy, value: hovering)
            .animation(theme.bouncy, value: target)
            .accessibilityElement().accessibilityLabel(name).accessibilityAddTraits(.isButton)
            .accessibilityAction { part.press(tile, spot) }
    }

    /// An app that still has to start jumps higher than one that is already open.
    private func leap(_ high: CGFloat? = nil) {
        guard theme.motion else { return }
        var much: CGFloat = 0.1
        if case .app = tile.kind, !tile.running { much = 0.42 }
        withAnimation(.easeOut(duration: 0.17)) { hop = size * (high ?? much) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) { withAnimation(.interpolatingSpring(stiffness: 300, damping: 11)) { hop = 0 } }
    }

    private var isGadget: Bool {
        if case .gadget = tile.kind { return true }
        return false
    }

    private var name: String {
        switch tile.kind {
        case .app(let id): return AppIcon.name(id)
        case .gadget(let gadget): return gadget.title
        case .downloads: return "Downloads"
        case .trash: return "Trash"
        }
    }

    @ViewBuilder private var face: some View {
        switch tile.kind {
        case .app(let id):
            if let icon = AppIcon.image(id) { Image(nsImage: icon).resizable().interpolation(.high) }
        case .gadget(let gadget): GadgetTile(gadget: gadget, size: size)
        case .downloads: Image(nsImage: DockTile.folder).resizable().interpolation(.high)
        case .trash:
            Image(nsImage: NSImage(named: model.trashFull ? NSImage.trashFullName : NSImage.trashEmptyName) ?? NSImage()).resizable()
        }
    }

    private static let folder: NSImage = {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        let icon = NSWorkspace.shared.icon(forFile: downloads?.path ?? "/")
        icon.size = NSSize(width: 128, height: 128)
        return icon
    }()

    private var mark: some View {
        let active: Bool
        if case .app(let id) = tile.kind { active = model.front == id } else { active = false }
        return Capsule(style: .circular).fill(active ? theme.hot : Ink.sand.opacity(0.7)).frame(width: active ? 12 : 4, height: 4).offset(y: 7)
            .animation(theme.spring, value: active)
    }

    private var label: some View {
        Text(name).loud(12).fixedSize().padding(.horizontal, 10).frame(height: 24).glass(Capsule(style: .circular), strong: true)
            .offset(y: -32).allowsHitTesting(false).transition(.scale(scale: 0.7, anchor: .bottom).combined(with: .opacity))
    }

    @ViewBuilder private var menu: some View {
        switch tile.kind {
        case .app(let id):
            Button("Open") { AppIcon.open(id) }
            Button("Show In Finder") { if let url = AppIcon.url(id) { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
            Button(tile.pinned ? "Remove From Dock" : "Keep In Dock") { part.pin(id, !tile.pinned) }
            if tile.running {
                Divider()
                Button("Hide") { NSRunningApplication.runningApplications(withBundleIdentifier: id).forEach { $0.hide() } }
                Button("Quit") { NSRunningApplication.runningApplications(withBundleIdentifier: id).forEach { $0.terminate() } }
            }
        case .gadget(let gadget):
            Button("Open Card") { part.card(tile, spot) }
            Button("Remove From Dock") { Stage.shared.change { $0.parts.dock.gadgets.removeAll { $0 == gadget } } }
        case .downloads:
            Button("Open Downloads") {
                if let url = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first { NSWorkspace.shared.open(url) }
            }
        case .trash:
            Button("Open Trash") { part.press(tile, spot) }
        }
        Divider()
        Button("Dock Settings…") { Stage.shared.openSettings() }
    }
}

/// A widget the size of an icon, twice as wide.
struct GadgetTile: View {
    @ObservedObject private var theme = Theme.shared
    let gadget: Gadget
    let size: CGFloat

    var body: some View {
        GlanceReader(gadget: gadget) { glance in
            HStack(spacing: size * 0.13) {
                ZStack {
                    if let level = glance.level {
                        DotRing(value: level, count: 18, dot: max(2, size * 0.055))
                    } else {
                        Circle().fill(theme.hot.opacity(0.2))
                    }
                    Image(systemName: glance.symbol).font(.system(size: size * 0.25, weight: .bold)).foregroundColor(theme.hot)
                }
                .frame(width: size * 0.66, height: size * 0.66)
                VStack(alignment: .leading, spacing: 0) {
                    Text(glance.main).font(.system(size: size * 0.27, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(Ink.sand).contentTransition(.numericText())
                    Text(glance.line).font(.system(size: size * 0.18, weight: .medium)).foregroundColor(Ink.muted)
                }
                .lineLimit(1).minimumScaleFactor(0.65)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, size * 0.13)
            .frame(width: size * 2.1, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(Ink.veil.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(Ink.veil.opacity(0.1), lineWidth: 0.8))
        }
    }
}

/// The newest files in Downloads, ready to open or drag away.
struct DownloadsCard: View {
    @State private var files: [URL] = []
    private var folder: URL? { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Downloads").loud(14, .bold)
                Spacer()
                Button("Open Folder") { if let folder = folder { NSWorkspace.shared.open(folder) } }.buttonStyle(PillButton())
            }
            if files.isEmpty { Text("Nothing here yet.").quiet(12) }
            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(Array(files.enumerated()), id: \.element) { i, url in
                        HStack(spacing: 10) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 28, height: 28)
                            Text(url.lastPathComponent).loud(12.5).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { NSWorkspace.shared.open(url) }
                        .onDrag { NSItemProvider(object: url as NSURL) }
                        .arrive(i < 10 ? i : -1, rise: 10)
                    }
                }
            }
        }
        .padding(16)
        .onAppear(perform: read)
    }

    private func read() {
        guard let folder = folder, let all = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.addedToDirectoryDateKey], options: [.skipsHiddenFiles]) else { return }
        func added(_ url: URL) -> Date {
            (try? url.resourceValues(forKeys: [.addedToDirectoryDateKey]))?.addedToDirectoryDate ?? .distantPast
        }
        files = Array(all.map { ($0, added($0)) }.sorted { $0.1 > $1.1 }.prefix(30).map { $0.0 })
    }
}
