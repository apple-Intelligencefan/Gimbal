import AppKit
import Quartz
import SwiftUI

/// The frame around every big tool.
struct ToolCard<Content: View>: View {
    @EnvironmentObject var model: FilesModel
    let title: String
    let line: String
    let content: Content

    init(_ title: String, _ line: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.line = line
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).loud(20, .bold)
                    Text(line).quiet(12).lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                Button { model.tool = nil } label: { Image(systemName: "xmark") }
                    .buttonStyle(DropButton(size: 28)).keyboardShortcut(.cancelAction).accessibilityLabel("Close")
            }
            content
        }
        .padding(20)
        .frame(maxWidth: 860, maxHeight: 620)
        .glass(round: 26, strong: true, lift: 30, inside: true)
        .padding(36)
    }
}

struct ToolLayer: View {
    @EnvironmentObject var model: FilesModel

    var body: some View {
        if let tool = model.tool {
            ZStack {
                Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { model.tool = nil }
                switch tool {
                case .disk(let url): DiskView(start: url)
                case .large(let url): LargeView(folder: url)
                case .twins(let url): TwinsView(folder: url)
                case .rename(let items): RenameView(items: items)
                case .look(let item): LookView(item: item)
                }
            }
            .transition(.opacity)
        }
    }
}

// MARK: - What takes space

struct DiskPart: Identifiable {
    let url: URL
    let name: String
    let size: Int64
    let isFolder: Bool
    var id: URL { url }
}

/// Every folder as a tile. The bigger the tile, the more space it takes.
struct DiskView: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject private var theme = Theme.shared
    @State private var folder: URL
    @State private var parts: [DiskPart] = []
    @State private var open = 0
    @State private var stop = StopSign()
    private let start: URL

    init(start: URL) {
        self.start = start
        _folder = State(initialValue: start)
    }

    private var total: Int64 { parts.reduce(0) { $0 + $1.size } }

    var body: some View {
        ToolCard("What Takes Space", folder.path) {
            HStack(spacing: 10) {
                Button { go(folder.deletingLastPathComponent()) } label: { Image(systemName: "chevron.up") }
                    .buttonStyle(DropButton(size: 26)).disabled(folder.path == start.path).accessibilityLabel("Up")
                Text(FileItem.size(total)).loud(15, .bold)
                if open > 0 {
                    ProgressView().controlSize(.small)
                    Text("\(open) folders to go").quiet(12)
                }
                Spacer()
                Button("Show In List") {
                    model.pane.go(folder)
                    model.tool = nil
                }
                .buttonStyle(PillButton())
            }
            GeometryReader { box in
                let shown = Array(parts.filter { $0.size > 0 }.sorted { $0.size > $1.size }.prefix(60))
                let frames = Tiles.lay(shown.map { Double($0.size) }, in: CGRect(origin: .zero, size: box.size))
                ZStack(alignment: .topLeading) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, part in
                        tile(part, frames[i], Double(i) / Double(max(1, shown.count)))
                    }
                }
            }
            .animation(theme.quick, value: parts.count)
        }
        .onAppear { read() }
        .onDisappear { stop.raise() }
    }

    private func tile(_ part: DiskPart, _ frame: CGRect, _ rank: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(12, min(frame.width, frame.height) / 5), style: .continuous)
        return Button {
            if part.isFolder { go(part.url) } else { NSWorkspace.shared.activateFileViewerSelecting([part.url]) }
        } label: {
            ZStack(alignment: .topLeading) {
                shape.fill(LinearGradient(
                    colors: [theme.hot.opacity(0.85 - rank * 0.65), theme.warm.opacity(0.55 - rank * 0.4)], startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.strokeBorder(Color.white.opacity(0.25), lineWidth: 0.8)
                if frame.width > 70 && frame.height > 36 {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(part.name).font(.system(size: 12, weight: .bold)).lineLimit(1).truncationMode(.middle)
                        Text(FileItem.size(part.size)).font(.system(size: 11).monospacedDigit()).opacity(0.85)
                    }
                    .foregroundColor(Ink.sand).padding(8)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .frame(width: max(1, frame.width - 4), height: max(1, frame.height - 4))
        .offset(x: frame.minX + 2, y: frame.minY + 2)
        .help("\(part.name), \(FileItem.size(part.size))")
        .accessibilityLabel("\(part.name), \(FileItem.size(part.size))")
    }

    private func go(_ url: URL) {
        folder = url
        read()
    }

    private func read() {
        stop.raise()
        let sign = StopSign()
        stop = sign
        parts = []
        open = 0
        let here = folder
        Walker.line.async {
            let urls = (try? FileManager.default.contentsOfDirectory(at: here, includingPropertiesForKeys: Array(FileItem.keys), options: [])) ?? []
            let items = urls.compactMap { FileItem($0) }
            let folders = items.filter { $0.isFolder }
            DispatchQueue.main.async {
                guard !sign.isUp else { return }
                parts = items.filter { !$0.isFolder }.map { DiskPart(url: $0.url, name: $0.name, size: $0.size, isFolder: false) }
                open = folders.count
                let names = Dictionary(folders.map { ($0.url, $0) }, uniquingKeysWith: { a, _ in a })
                Walker.sizes(of: folders.map { $0.url }, stop: sign) { url, size in
                    guard !sign.isUp, let item = names[url] else { return }
                    open -= 1
                    parts.append(DiskPart(url: url, name: item.name, size: size, isFolder: item.opensInside))
                }
            }
        }
    }
}

// MARK: - Large files and duplicates

struct FileRow: View {
    @ObservedObject private var theme = Theme.shared
    let item: FileItem
    @Binding var on: Bool

    var body: some View {
        HStack(spacing: 10) {
            Toggle(item.name, isOn: $on).labelsHidden().toggleStyle(.checkbox)
            Image(nsImage: Icons.image(item)).resizable().frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).loud(12.5).lineLimit(1).truncationMode(.middle)
                Text(item.url.deletingLastPathComponent().path.replacingOccurrences(of: Walker.home.path, with: "~")).quiet(10.5).lineLimit(1).truncationMode(.head)
            }
            Spacer()
            Text(FileItem.size(item.size)).font(.system(size: 12, weight: .semibold).monospacedDigit()).foregroundColor(theme.hot)
            Button { NSWorkspace.shared.activateFileViewerSelecting([item.url]) } label: { Image(systemName: "magnifyingglass") }
                .buttonStyle(DropButton(size: 22)).accessibilityLabel("Show In Finder")
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
    }
}

struct LargeView: View {
    @EnvironmentObject var model: FilesModel
    let folder: URL
    @State private var items: [FileItem]?
    @State private var chosen: Set<URL> = []
    @State private var stop = StopSign()

    var body: some View {
        ToolCard("Large Files", folder.path) {
            if let items = items {
                if items.isEmpty { Text("Nothing here is larger than 20 MB.").quiet(13) }
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(items) { item in FileRow(item: item, on: choice($chosen, item.url)) }
                    }
                }
                TrashFoot(chosen: $chosen, sizes: items) { gone in self.items?.removeAll { gone.contains($0.url) } }
            } else {
                Busy(text: "Looking through every folder")
            }
        }
        .onAppear { Walker.large(folder, stop: stop) { items = $0 } }
        .onDisappear { stop.raise() }
    }
}

struct TwinsView: View {
    @EnvironmentObject var model: FilesModel
    let folder: URL
    @State private var groups: [[FileItem]]?
    @State private var chosen: Set<URL> = []
    @State private var news = "Looking for files of the same size"
    @State private var stop = StopSign()

    var body: some View {
        ToolCard("Duplicates", folder.path) {
            if let groups = groups {
                if groups.isEmpty { Text("Every file here is one of a kind.").quiet(13) } else {
                    HStack {
                        Text("\(groups.count) files have copies. The oldest one is first in every group.").quiet(12)
                        Spacer()
                        Button("Choose All But The Oldest") { chosen = Set(groups.flatMap { $0.dropFirst().map { $0.url } }) }.buttonStyle(PillButton())
                    }
                }
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                            VStack(spacing: 0) {
                                ForEach(group) { item in FileRow(item: item, on: keepOne(group, item.url)) }
                            }
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
                        }
                    }
                }
                TrashFoot(chosen: $chosen, sizes: groups.flatMap { $0 }) { gone in
                    self.groups = groups.map { $0.filter { !gone.contains($0.url) } }.filter { $0.count > 1 }
                }
            } else {
                Busy(text: news)
            }
        }
        .onAppear { Walker.twins(folder, stop: stop, news: { news = $0 }, done: { groups = $0 }) }
        .onDisappear { stop.raise() }
    }

    /// One copy always has to stay.
    private func keepOne(_ group: [FileItem], _ url: URL) -> Binding<Bool> {
        Binding(
            get: { chosen.contains(url) },
            set: { on in
                if !on { chosen.remove(url) } else if group.filter({ !chosen.contains($0.url) }).count > 1 { chosen.insert(url) } else {
                    FileJobs.shared.message = "One copy always stays."
                }
            })
    }
}

private func choice(_ set: Binding<Set<URL>>, _ url: URL) -> Binding<Bool> {
    Binding(get: { set.wrappedValue.contains(url) }, set: { if $0 { set.wrappedValue.insert(url) } else { set.wrappedValue.remove(url) } })
}

struct Busy: View {
    let text: String
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(text).quiet(12.5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct TrashFoot: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject private var jobs = FileJobs.shared
    @Binding var chosen: Set<URL>
    let sizes: [FileItem]
    let done: (Set<URL>) -> Void

    var body: some View {
        let total = sizes.filter { chosen.contains($0.url) }.reduce(Int64(0)) { $0 + $1.size }
        HStack {
            Text(chosen.isEmpty ? "Choose what may go to the Trash." : "\(chosen.count) chosen, \(FileItem.size(total))").quiet(12)
            Spacer()
            Button("Move To Trash") {
                let list = Array(chosen)
                FileJobs.shared.trash(list) {
                    // Only what really went away leaves the list.
                    let gone = Set(list.filter { !FileManager.default.fileExists(atPath: $0.path) })
                    chosen.subtract(gone)
                    done(gone)
                    model.reloadAll()
                }
            }
            .buttonStyle(PillButton(on: !chosen.isEmpty)).disabled(chosen.isEmpty || jobs.busy != nil)
        }
    }
}

// MARK: - Many names at once

struct RenameView: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject private var theme = Theme.shared
    let items: [FileItem]
    @State private var plan = NamePlan()

    var body: some View {
        let new = plan.names(items.map { $0.name })
        let wrong = trouble(new)
        ToolCard("Rename \(items.count) Items", "The part behind the dot stays the same.") {
            HStack(spacing: 10) {
                field("Find", $plan.find)
                field("Replace With", $plan.replace)
            }
            HStack(spacing: 10) {
                field("Put In Front", $plan.before)
                field("Put Behind", $plan.after)
            }
            HStack(spacing: 14) {
                Picker("Letters", selection: $plan.letters) { ForEach(NamePlan.Letters.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).frame(width: 380)
                Toggle("Number Them", isOn: $plan.number).toggleStyle(.switch).tint(theme.hot).controlSize(.small)
                if plan.number { Stepper("From \(plan.from)", value: $plan.from, in: 0...9999) }
            }
            .font(.system(size: 12.5)).foregroundColor(Ink.sand)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                        HStack(spacing: 10) {
                            Text(item.name).quiet(12).lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "arrow.right").font(.system(size: 10, weight: .bold)).foregroundColor(Ink.muted)
                            Text(new[i]).font(.system(size: 12, weight: .semibold)).foregroundColor(new[i] == item.name ? Ink.muted : theme.hot)
                                .lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            HStack {
                if let wrong = wrong { Text(wrong).font(.system(size: 12, weight: .semibold)).foregroundColor(theme.hot) }
                Spacer()
                Button("Rename") {
                    FileJobs.shared.renameAll(Array(zip(items.map { $0.url }, new))) { model.reloadAll() }
                    model.tool = nil
                }
                .buttonStyle(PillButton(on: true)).disabled(wrong != nil || new == items.map { $0.name })
            }
        }
    }

    private func field(_ title: String, _ text: Binding<String>) -> some View {
        TextField(title, text: text).textFieldStyle(.roundedBorder)
    }

    private func trouble(_ new: [String]) -> String? {
        for name in new { if let wrong = FileJobs.trouble(name) { return wrong } }
        let folders = items.map { $0.url.deletingLastPathComponent().path.lowercased() }
        let paths = zip(folders, new).map { $0 + "/" + $1.lowercased() }
        if Set(paths).count < paths.count { return "Two of them would get the same name." }
        // A name that is taken by something that is not renamed itself.
        let own = Set(items.map { $0.url.path.lowercased() })
        for (item, name) in zip(items, new) where name != item.name {
            let path = item.url.deletingLastPathComponent().appendingPathComponent(name).path
            if !own.contains(path.lowercased()) && FileManager.default.fileExists(atPath: path) { return "\(name) is already there." }
        }
        return nil
    }
}

// MARK: - Looking inside a file

/// Apple's own preview, the same as Quick Look in the Finder.
struct Preview: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> NSView {
        guard let view = QLPreviewView(frame: .zero, style: .normal) else { return NSView() }
        view.autostarts = false
        view.shouldCloseWithWindow = true
        view.previewItem = url as NSURL
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard let view = view as? QLPreviewView, view.previewItem?.previewItemURL != url else { return }
        view.previewItem = url as NSURL
    }
}

struct LookView: View {
    let item: FileItem

    var body: some View {
        ToolCard(item.name, "\(FileItem.size(item.size))  \(item.dateText)") {
            Preview(url: item.url).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The column on the right.
struct PreviewSide: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject var pane: PaneModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let item = pane.picked.first, pane.chosen.count == 1 {
                Preview(url: item.url).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(item.name).loud(14, .bold).lineLimit(2)
                line("Kind", item.kind)
                line("Size", FileItem.size(item.size))
                line("Changed", item.dateText)
                HStack(spacing: 6) {
                    Button("Open") { pane.open([item]) }.buttonStyle(PillButton(on: true))
                    Button("Copy Path") { model.copyPath() }.buttonStyle(PillButton())
                }
            } else {
                Spacer()
                VStack(spacing: 8) {
                    DotRing(value: 0.7, count: 20, dot: 4).frame(width: 60, height: 60)
                    Text(pane.chosen.count > 1 ? "\(pane.chosen.count) items" : "Click a file to see it here.").quiet(12).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            }
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .glass(round: 18, inside: true)
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).quiet(11.5)
            Spacer()
            Text(value).font(.system(size: 11.5, weight: .medium)).foregroundColor(Ink.sand).lineLimit(1)
        }
    }
}
