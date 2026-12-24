import AppKit
import SwiftUI

struct FilesRoot: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var jobs = FileJobs.shared

    var body: some View {
        HStack(spacing: 10) {
            FilesSide(pane: model.pane).frame(width: 186)
            VStack(spacing: 10) {
                FilesBar(pane: model.pane)
                HStack(spacing: 10) {
                    ForEach(Array(model.panes.enumerated()), id: \.element.id) { i, pane in PaneView(pane: pane, index: i) }
                    if model.settings.preview { PreviewSide(pane: model.pane).frame(width: 236) }
                }
            }
            .padding(.top, 4)
        }
        .padding(10)
        .background(back)
        .overlay { ToolLayer() }
        .overlay { if model.palette { PaletteView(pane: model.pane) } }
        .overlay(alignment: .bottom) { sign }
        .animation(theme.quick, value: model.tool?.id)
        .dressed(.files)
        .tint(theme.hot)
        .ignoresSafeArea()
    }

    private var back: some View {
        GeometryReader { box in
            ZStack {
                BlurBack(material: .underWindowBackground)
                (theme.skin(.files).paint.map { Color(nsColor: $0) } ?? Ink.back).opacity(theme.skin(.files).mode == .color ? 0.92 : 0.72)
                Circle().fill(RadialGradient(colors: [theme.hot.opacity(0.26), theme.hot.opacity(0)], center: .center, startRadius: 0, endRadius: box.size.width * 0.3))
                    .frame(width: box.size.width * 0.6, height: box.size.width * 0.6)
                    .position(x: box.size.width * 0.95, y: 0)
                Circle().fill(RadialGradient(colors: [theme.warm.opacity(0.18), theme.warm.opacity(0)], center: .center, startRadius: 0, endRadius: box.size.width * 0.3))
                    .frame(width: box.size.width * 0.6, height: box.size.width * 0.6)
                    .position(x: box.size.width * 0.1, y: box.size.height)
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private var sign: some View {
        if let text = jobs.busy ?? jobs.message {
            HStack(spacing: 9) {
                if jobs.busy != nil { ProgressView().controlSize(.small) }
                Text(text).loud(12.5)
                if jobs.busy == nil && jobs.canUndo { Button("Undo") { jobs.undo { model.reloadAll() } }.buttonStyle(PillButton()) }
            }
            .padding(.horizontal, 16).frame(height: 38)
            .glass(Capsule(style: .circular), strong: true, lift: 10, inside: true)
            .padding(.bottom, 22)
            .task(id: text) {
                guard jobs.busy == nil else { return }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                if !Task.isCancelled { jobs.message = nil }
            }
        }
    }
}

struct FilesSide: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject var pane: PaneModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Files").loud(19, .heavy).padding(.leading, 9).padding(.top, 34).padding(.bottom, 10)
            ForEach(FilesModel.spots) { spot in row(spot) }
            Text("Disks").quiet(11).padding(.leading, 9).padding(.top, 14).padding(.bottom, 2)
            ScrollView {
                VStack(spacing: 2) { ForEach(model.disks) { spot in row(spot) } }
            }
            Spacer(minLength: 0)
            tool("What Takes Space", "chart.pie.fill") { model.tool = .disk(pane.folder) }
            tool("Large Files", "arrow.up.left.and.arrow.down.right") { model.tool = .large(pane.folder) }
            tool("Duplicates", "square.on.square") { model.tool = .twins(pane.folder) }
        }
        .padding(9)
        .frame(maxHeight: .infinity)
        .glass(round: 20, inside: true)
    }

    private func row(_ spot: Spot) -> some View {
        let here = pane.folder.path == spot.url.standardizedFileURL.path
        return Button { pane.go(spot.url) } label: { label(spot.title, spot.symbol, here) }
            .buttonStyle(.plain)
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                for provider in providers {
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in
                        guard let url = url, url.isFileURL else { return }
                        DispatchQueue.main.async { FileJobs.shared.bring([url], to: spot.url, move: false) { _ in model.reloadAll() } }
                    }
                }
                return true
            }
    }

    private func tool(_ title: String, _ symbol: String, _ work: @escaping () -> Void) -> some View {
        Button(action: work) { label(title, symbol, false) }.buttonStyle(.plain)
    }

    private func label(_ title: String, _ symbol: String, _ on: Bool) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).frame(width: 18).foregroundColor(on ? Ink.back : theme.hot)
            Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(on ? Ink.back : Ink.sand).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(on ? theme.hot : Color.clear))
        .contentShape(Rectangle())
    }
}

struct FilesBar: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject var pane: PaneModel
    @ObservedObject private var theme = Theme.shared

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(theme.hot)
                SearchField(text: $pane.query)
                if pane.isSearch {
                    Button { pane.query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain).foregroundColor(Ink.muted).accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, 13).frame(height: 34)
            .glass(Capsule(style: .circular), inside: true)
            Button { model.palette = true } label: { Text("⌘K").padding(.horizontal, 8) }.buttonStyle(DropButton(size: 34)).help("Go anywhere or do anything")
            Button { model.newFolder() } label: { Image(systemName: "folder.badge.plus") }.buttonStyle(DropButton(size: 34)).help("New Folder").accessibilityLabel("New Folder")
            toggle("eye", "Hidden Files", model.settings.hidden) { model.change { $0.hidden.toggle() } }
            toggle("rectangle.split.2x1", "Two Panes", model.settings.twoPanes) { model.change { $0.twoPanes.toggle() } }
            toggle("sidebar.right", "Preview", model.settings.preview) { model.change { $0.preview.toggle() } }
        }
        .frame(height: 38)
    }

    private func toggle(_ symbol: String, _ title: String, _ on: Bool, _ work: @escaping () -> Void) -> some View {
        Button(action: work) { Image(systemName: symbol) }.buttonStyle(DropButton(size: 34, on: on)).help(title).accessibilityLabel(title)
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A plain text field that ⌘F can find.
struct SearchField: NSViewRepresentable {
    @Binding var text: String
    static weak var last: NSTextField?

    func makeCoordinator() -> Keeper { Keeper(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.textColor = Palette.sand
        field.placeholderString = "Search In This Folder"
        field.delegate = context.coordinator
        SearchField.last = field
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }

    final class Keeper: NSObject, NSTextFieldDelegate {
        var parent: SearchField
        init(_ parent: SearchField) { self.parent = parent }

        func controlTextDidChange(_ note: Notification) {
            if let field = note.object as? NSTextField { parent.text = field.stringValue }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            guard command == #selector(NSResponder.cancelOperation(_:)) else { return false }
            parent.text = ""
            control.window?.makeFirstResponder(nil)
            return true
        }
    }
}

// MARK: - Go anywhere

struct Command: Identifiable {
    let id = UUID()
    let title: String
    let line: String
    let symbol: String
    let work: () -> Void
}

/// ⌘K: type where you want to go or what you want to do.
struct PaletteView: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject var pane: PaneModel
    @ObservedObject private var theme = Theme.shared
    @FocusState private var typing: Bool
    @State private var text = ""
    @State private var at = 0

    var body: some View {
        let list = commands
        ZStack(alignment: .top) {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { model.palette = false }
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "command").foregroundColor(theme.hot)
                    TextField("Folder, path or command", text: $text)
                        .textFieldStyle(.plain).font(.system(size: 17, weight: .medium)).focused($typing)
                        .onSubmit { run(list) }
                        .onExitCommand { model.palette = false }
                        .onMoveCommand { way in
                            if way == .down { at = min(list.count - 1, at + 1) } else if way == .up { at = max(0, at - 1) }
                        }
                }
                .padding(.horizontal, 6).frame(height: 36)
                ForEach(Array(list.enumerated()), id: \.offset) { i, command in
                    Button {
                        at = i
                        run(list)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: command.symbol).frame(width: 20).foregroundColor(i == at ? Ink.back : theme.hot)
                            Text(command.title).font(.system(size: 13, weight: .semibold)).foregroundColor(i == at ? Ink.back : Ink.sand)
                            Spacer()
                            Text(command.line).font(.system(size: 11)).foregroundColor(i == at ? Ink.back.opacity(0.8) : Ink.muted).lineLimit(1).truncationMode(.head)
                        }
                        .padding(.horizontal, 10).frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(i == at ? theme.hot : Color.clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(width: 560)
            .glass(round: 24, strong: true, lift: 26, inside: true)
            .padding(.top, 90)
        }
        .onAppear { typing = true }
        .onChange(of: text) { _ in at = 0 }
    }

    private func run(_ list: [Command]) {
        guard list.indices.contains(at) else { return }
        let command = list[at]
        model.palette = false
        command.work()
    }

    private var commands: [Command] {
        let words = text.trimmingCharacters(in: .whitespaces)
        var list: [Command] = []
        if words.hasPrefix("/") || words.hasPrefix("~") {
            let path = (words as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: path) { list.append(place(FileManager.default.displayName(atPath: path), "arrow.right.circle.fill", url)) }
            // The folders that start with what you typed so far.
            let folder = words.hasSuffix("/") ? url : url.deletingLastPathComponent()
            let start = words.hasSuffix("/") ? "" : url.lastPathComponent.lowercased()
            let names = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
            for url in names.sorted(by: { $0.path < $1.path }) where url.lastPathComponent.lowercased().hasPrefix(start) && url.hasDirectoryPath {
                list.append(place(url.lastPathComponent, "folder.fill", url))
                if list.count > 9 { break }
            }
            return list
        }
        list += FilesModel.spots.map { place($0.title, $0.symbol, $0.url) }
        list += model.disks.map { place($0.title, $0.symbol, $0.url) }
        if !words.isEmpty { list += pane.items.filter { $0.opensInside }.map { place($0.name, "folder.fill", $0.url) } }
        let folder = pane.folder
        list += [
            Command(title: "New Folder", line: "⇧⌘N", symbol: "folder.badge.plus") { model.newFolder() },
            Command(title: "What Takes Space", line: "In this folder", symbol: "chart.pie.fill") { model.tool = .disk(folder) },
            Command(title: "Large Files", line: "In this folder", symbol: "arrow.up.left.and.arrow.down.right") { model.tool = .large(folder) },
            Command(title: "Duplicates", line: "In this folder", symbol: "square.on.square") { model.tool = .twins(folder) },
            Command(title: "Count Folders", line: "Real sizes", symbol: "sum") { pane.countSizes() },
            Command(title: "Hidden Files", line: "⇧⌘.", symbol: "eye") { model.change { $0.hidden.toggle() } },
            Command(title: "Two Panes", line: "⌘2", symbol: "rectangle.split.2x1") { model.change { $0.twoPanes.toggle() } },
            Command(title: "Preview", line: "⌘3", symbol: "sidebar.right") { model.change { $0.preview.toggle() } },
            Command(title: "Git Marks", line: "On or off", symbol: "arrow.triangle.branch") { model.change { $0.gitMarks.toggle() } },
            Command(title: "Folder Sizes", line: "On or off", symbol: "internaldrive") { model.change { $0.sizes.toggle() } },
            Command(title: "Copy Path", line: "⌥⌘C", symbol: "link") { model.copyPath() },
            Command(title: "Open In Terminal", line: "This folder", symbol: "terminal.fill") { model.terminal() },
        ]
        guard !words.isEmpty else { return Array(list.prefix(9)) }
        let parts = words.lowercased().split(separator: " ")
        return Array(list.filter { command in parts.allSatisfy { command.title.lowercased().contains($0) } }.prefix(9))
    }

    private func place(_ title: String, _ symbol: String, _ url: URL) -> Command {
        Command(title: title, line: url.path.replacingOccurrences(of: Walker.home.path, with: "~"), symbol: symbol) { pane.go(url) }
    }
}
