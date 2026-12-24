import AppKit
import SwiftUI

final class ClipModel: ObservableObject {
    @Published var search = ""
    @Published var kind: Clip.Kind?
    @Published var chosen = 0
}

/// The window with everything you copied. It opens with a shortcut, above the app you are in.
final class ClipPart: NSObject, PartHost {
    private var settings = ClipboardSettings()
    private var panel: GlassPanel?
    private var outside: Any?
    private var keys: Any?
    private var taps: Any?
    private var tapped = Date.distantPast
    private var leftDown = false
    private let model = ClipModel()

    func apply(_ config: Config) {
        settings = config.parts.clipboard
        ClipStore.shared.start(settings)
        HotKeys.shared.set("clipboard", [(settings.shortcut, { [weak self] in self?.toggle() })])
        if settings.doubleTap && taps == nil {
            taps = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] in self?.tap($0) }
        } else if !settings.doubleTap, let old = taps {
            NSEvent.removeMonitor(old)
            taps = nil
        }
    }

    func stop() {
        close()
        HotKeys.shared.clear("clipboard")
        if let taps = taps { NSEvent.removeMonitor(taps) }
        taps = nil
        ClipStore.shared.stop()
    }

    /// The left Command key twice, with nothing in between. The right one belongs to the trackpad.
    private func tap(_ event: NSEvent) {
        guard event.type == .flagsChanged, event.keyCode == 55 else {
            tapped = .distantPast
            leftDown = false
            return
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command {
            leftDown = true
        } else if flags.isEmpty && leftDown {
            leftDown = false
            if Date().timeIntervalSince(tapped) < 0.35 {
                tapped = .distantPast
                toggle()
            } else {
                tapped = Date()
            }
        }
    }

    // MARK: Window

    func toggle() {
        if panel != nil {
            close()
            return
        }
        guard let screen = NSScreen.under(NSEvent.mouseLocation) else { return }
        model.search = ""
        model.kind = nil
        model.chosen = 0
        let new = GlassPanel(level: .popUpMenu, takesKeys: true, place: .clipboard)
        new.onEscape = { [weak self] in self?.close() }
        new.show(PopIn(above: false) { ClipView(model: model, part: self) }.padding(24))
        let size = NSSize(width: 668, height: 488)
        new.setFrame(NSRect(
            x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2 + 60, width: size.width, height: size.height), display: true)
        new.orderFrontRegardless()
        new.makeKey()
        panel = new
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.close() }
        keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in self?.key(event) == true ? nil : event }
    }

    func close() { close(soft: true) }

    private func close(soft: Bool) {
        guard let old = panel else { return }
        if let outside = outside { NSEvent.removeMonitor(outside) }
        if let keys = keys { NSEvent.removeMonitor(keys) }
        outside = nil
        keys = nil
        panel = nil
        old.leave(soft: soft)
    }

    static func list(_ items: [Clip], _ search: String, _ kind: Clip.Kind?) -> [Clip] {
        let words = search.lowercased().split(separator: " ").map(String.init)
        let fit = items.filter { clip in
            if let kind = kind, clip.kind != kind { return false }
            guard !words.isEmpty else { return true }
            // A login code is not found by searching for its digits.
            let text = (clip.secret ? "code" : clip.text).lowercased() + " " + AppIcon.name(clip.app ?? "").lowercased()
            return words.allSatisfy { text.contains($0) }
        }
        return fit.filter { $0.pinned } + fit.filter { !$0.pinned }
    }

    private var list: [Clip] { ClipPart.list(ClipStore.shared.items, model.search, model.kind) }

    private func key(_ event: NSEvent) -> Bool {
        guard event.window === panel else { return false }
        let now = list, command = event.modifierFlags.contains(.command)
        switch event.keyCode {
        case 125: model.chosen = min(max(0, now.count - 1), model.chosen + 1)
        case 126: model.chosen = max(0, model.chosen - 1)
        case 36, 76:
            if now.indices.contains(model.chosen) { use(now[model.chosen], plain: event.modifierFlags.contains(.shift)) }
        case 51 where command:
            if now.indices.contains(model.chosen) { ClipStore.shared.forget(now[model.chosen]) }
        case 53: close()
        default:
            // ⌘1 to ⌘9 take that copy at once.
            guard command, let digit = event.charactersIgnoringModifiers.flatMap({ Int($0) }), (1...9).contains(digit) else { return false }
            if now.indices.contains(digit - 1) { use(now[digit - 1]) }
        }
        return true
    }

    func use(_ clip: Clip, plain: Bool = false) {
        ClipStore.shared.copy(clip, plain: plain)
        Haptic.tap(.done)
        // Gone at once, because the app below has to get the keyboard back.
        close(soft: false)
        guard settings.pasteAtOnce else {
            Stage.shared.sign("doc.on.doc", "Copied", clip.secret ? "" : String(clip.title.prefix(40)))
            return
        }
        // Your own app gets the keyboard back first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { Synth.press("cmd+v") }
    }
}

struct ClipView: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var store = ClipStore.shared
    @ObservedObject var model: ClipModel
    let part: ClipPart
    @FocusState private var typing: Bool

    var body: some View {
        let list = ClipPart.list(store.items, model.search, model.kind)
        let chosen = list.indices.contains(model.chosen) ? list[model.chosen] : nil
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .semibold)).foregroundColor(theme.hot)
                TextField("Search Everything You Copied", text: $model.search)
                    .textFieldStyle(.plain).font(.system(size: 17, weight: .medium)).foregroundColor(Ink.sand).focused($typing)
                    .onChange(of: model.search) { _ in model.chosen = 0 }
                Text("\(list.count)").quiet(12).monospacedDigit()
            }
            .padding(.horizontal, 18).frame(height: 54)
            HStack(spacing: 6) {
                Button("All") { pick(nil) }.buttonStyle(PillButton(on: model.kind == nil))
                ForEach(Clip.Kind.allCases) { kind in
                    Button(kind.title) { pick(kind) }.buttonStyle(PillButton(on: model.kind == kind))
                }
                Spacer()
            }
            .padding(.horizontal, 16).padding(.bottom, 10)
            HStack(spacing: 0) {
                rows(list).frame(width: 330)
                Rectangle().fill(Ink.veil.opacity(0.08)).frame(width: 1)
                detail(chosen).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(spacing: 14) {
                Text("↩ Paste")
                Text("⇧↩ Plain Text")
                Text("⌘⌫ Forget")
                Spacer()
                Button("Forget Everything") { store.forgetAll() }.buttonStyle(.plain).help("Pinned copies stay.")
            }
            .quiet(11).padding(.horizontal, 18).frame(height: 34)
        }
        .frame(width: 620, height: 440)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glass(round: 26, strong: true, lift: 16)
        .onAppear { DispatchQueue.main.async { typing = true } }
    }

    private func pick(_ kind: Clip.Kind?) {
        model.kind = kind
        model.chosen = 0
    }

    private func rows(_ list: [Clip]) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, clip in
                        row(clip, i).arrive(i < 10 ? i : -1, rise: 10).id(clip.id)
                            .onTapGesture(count: 2) { part.use(clip) }
                            .simultaneousGesture(TapGesture().onEnded { model.chosen = i })
                    }
                }
                .padding(8)
            }
            .onChange(of: model.chosen) { at in
                Haptic.tap()
                if list.indices.contains(at) { withAnimation(theme.quick) { reader.scrollTo(list[at].id) } }
            }
        }
        .overlay { if list.isEmpty { Text(store.items.isEmpty ? "What You Copy Shows Up Here" : "Nothing Found").quiet(13) } }
    }

    private func row(_ clip: Clip, _ i: Int) -> some View {
        let on = i == model.chosen
        return HStack(spacing: 10) {
            Image(systemName: clip.kind.symbol).font(.system(size: 12, weight: .semibold)).foregroundColor(on ? Ink.back : theme.hot).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(clip.secret ? "Login Code ••••" : clip.title).font(.system(size: 13, weight: .medium))
                    .foregroundColor(on ? Ink.back : Ink.sand).lineLimit(1)
                Text(AppIcon.name(clip.app ?? "")).font(.system(size: 10.5)).foregroundColor(on ? Ink.back.opacity(0.7) : Ink.muted)
            }
            Spacer(minLength: 0)
            if clip.pinned { Image(systemName: "pin.fill").font(.system(size: 10)).foregroundColor(on ? Ink.back : theme.hot) }
            if i < 9 { Text("⌘\(i + 1)").font(.system(size: 10.5).monospacedDigit()).foregroundColor(on ? Ink.back.opacity(0.7) : Ink.muted) }
        }
        .padding(.horizontal, 10).frame(height: 40)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(on ? theme.hot : Color.clear))
        .animation(theme.quick, value: on)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Paste") { part.use(clip) }
            Button(clip.pinned ? "Unpin" : "Pin") { store.pin(clip) }
            Button("Forget") { store.forget(clip) }
        }
    }

    @ViewBuilder private func detail(_ clip: Clip?) -> some View {
        if let clip = clip {
            VStack(alignment: .leading, spacing: 10) {
                switch clip.kind {
                case .picture:
                    if let image = store.picture(clip) {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                case .color:
                    RoundedRectangle(cornerRadius: 14).fill(ClipView.color(clip.text)).frame(height: 120)
                    Text(clip.title).loud(16).monospaced()
                default:
                    ScrollView {
                        Text(clip.secret ? "A login code. It is forgotten after 10 minutes." : String(clip.text.prefix(4000)))
                            .font(.system(size: 12.5)).foregroundColor(Ink.sand).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    Button(clip.pinned ? "Unpin" : "Pin") { store.pin(clip) }.buttonStyle(PillButton(on: clip.pinned))
                    if clip.kind == .link, let url = URL(string: clip.text.trimmingCharacters(in: .whitespacesAndNewlines)) {
                        Button("Open") {
                            part.close()
                            NSWorkspace.shared.open(url)
                        }.buttonStyle(PillButton())
                    }
                    if clip.kind == .files {
                        Button("Show In Finder") {
                            part.close()
                            NSWorkspace.shared.activateFileViewerSelecting(clip.paths.map { URL(fileURLWithPath: $0) })
                        }.buttonStyle(PillButton())
                    }
                }
                Text(clip.at, format: .relative(presentation: .named)).quiet(11)
            }
            .padding(16)
        }
    }

    static func color(_ text: String) -> Color {
        var hex = text.trimmingCharacters(in: CharacterSet(charactersIn: "# \n\t"))
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        let value = UInt64(hex.prefix(6), radix: 16) ?? 0
        return Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
