import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// One folder: a path you can click, the list, and a line with the totals.
struct PaneView: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject var pane: PaneModel
    @ObservedObject private var theme = Theme.shared
    @State private var dropping = false
    let index: Int

    private var active: Bool { model.panes.count == 1 || model.active == index }

    var body: some View {
        VStack(spacing: 0) {
            PathBar(pane: pane).padding(.horizontal, 12).padding(.vertical, 9)
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
            if let trouble = pane.trouble {
                note("lock.fill", "This folder does not open", trouble)
            } else if pane.items.isEmpty && !pane.searching {
                note(pane.isSearch ? "magnifyingglass" : "folder", pane.isSearch ? "Nothing Found" : "Empty Folder", pane.isSearch ? "Try fewer letters." : "Drop files here, or press ⇧⌘N for a new folder.")
            } else {
                list
            }
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
            foot
        }
        .glass(round: 18, inside: true)
        .overlay(RoundedRectangle(cornerRadius: 18 * theme.glass.round, style: .continuous)
            .strokeBorder(theme.hot.opacity(dropping ? 0.9 : (active && model.panes.count > 1 ? 0.45 : 0)), lineWidth: dropping ? 2 : 1)
            .allowsHitTesting(false))
        .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in take(providers) }
        .simultaneousGesture(TapGesture().onEnded { model.active = index })
        .onChange(of: pane.chosen) { new in if !new.isEmpty { model.active = index } }
    }

    private var list: some View {
        Table(selection: $pane.chosen, sortOrder: $pane.order) {
            TableColumn("Name", value: \.name, comparator: String.StandardComparator.localizedStandard) { item in
                NameCell(item: item, pane: pane)
            }
            .width(min: 170, ideal: 300)
            TableColumn("Size", value: \.size) { item in
                Text(FileItem.size(item.size)).font(.system(size: 12).monospacedDigit()).foregroundColor(Ink.muted)
            }
            .width(min: 60, ideal: 80, max: 110)
            TableColumn("Changed", value: \.date) { item in
                Text(item.dateText).font(.system(size: 12).monospacedDigit()).foregroundColor(Ink.muted)
            }
            .width(min: 60, ideal: 130, max: 170)
            TableColumn("Kind", value: \.kind) { item in
                Text(item.kind).font(.system(size: 12)).foregroundColor(Ink.muted).lineLimit(1)
            }
            .width(min: 40, ideal: 110)
        } rows: {
            ForEach(pane.items) { item in
                TableRow(item).itemProvider { NSItemProvider(object: item.url as NSURL) }
            }
        }
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .scrollContentBackground(.hidden)
        .padding(.horizontal, 5)
        .contextMenu(forSelectionType: URL.self) { urls in
            menu(urls)
        } primaryAction: { urls in
            pane.open(pane.items.filter { urls.contains($0.id) })
        }
    }

    @ViewBuilder private func menu(_ urls: Set<URL>) -> some View {
        let list = pane.items.filter { urls.contains($0.id) }
        if list.isEmpty {
            Button("New Folder") { model.active = index; model.newFolder() }
            Button("Paste") { pane.paste(move: false) }
            Divider()
            Button("What Takes Space Here") { model.tool = .disk(pane.folder) }
            Button("Large Files") { model.tool = .large(pane.folder) }
            Button("Duplicates") { model.tool = .twins(pane.folder) }
            Button("Open In Terminal") { model.active = index; model.terminal() }
        } else {
            Button("Open") { pane.open(list) }
            if list.count == 1 {
                Button("Quick Look") { model.tool = .look(list[0]) }
                Button("Rename") { model.renaming = list[0].url }
            } else {
                Button("Rename \(list.count) Items…") { model.tool = .rename(list) }
            }
            Button("Show In Finder") { NSWorkspace.shared.activateFileViewerSelecting(list.map { $0.url }) }
            Divider()
            Button("Copy") { pick(urls); pane.copyPicked() }
            Button("Copy Path") { pick(urls); model.copyPath() }
            Button("Duplicate") { pick(urls); model.duplicate() }
            Button("Make Zip") { FileJobs.shared.zip(list.map { $0.url }, in: pane.folder) { pane.load() } }.disabled(pane.isSearch)
            if model.panes.count > 1 {
                Button("Copy To Other Side") { pick(urls); model.toOtherPane(move: false) }
                Button("Move To Other Side") { pick(urls); model.toOtherPane(move: true) }
            }
            Divider()
            Button("Move To Trash") { pick(urls); pane.trashPicked() }
        }
    }

    private func pick(_ urls: Set<URL>) {
        model.active = index
        pane.chosen = urls
    }

    private func note(_ symbol: String, _ title: String, _ line: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 34, weight: .semibold)).foregroundColor(theme.hot)
            Text(title).loud(16, .bold)
            Text(line).quiet(12).multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .contextMenu { menu([]) }
    }

    private var foot: some View {
        HStack(spacing: 10) {
            if pane.searching {
                ProgressView().controlSize(.small)
                Text("Searching, \(pane.items.count) found").quiet(11)
            } else {
                let picked = pane.picked
                let known = picked.reduce(Int64(0)) { $0 + max(0, $1.size) }
                Text(picked.isEmpty ? "\(pane.items.count) items" : "\(picked.count) of \(pane.items.count), \(FileItem.size(known))").quiet(11)
            }
            Spacer()
            if !pane.branch.isEmpty { Label(pane.branch, systemImage: "arrow.triangle.branch").quiet(11) }
            if pane.items.contains(where: { $0.isFolder && $0.size < 0 }) {
                Button("Count Folders") { pane.countSizes() }.buttonStyle(PillButton())
            }
        }
        .padding(.horizontal, 12).frame(height: 34)
    }

    private func take(_ providers: [NSItemProvider]) -> Bool {
        // ⌥ copies, like everywhere on a Mac.
        let copy = NSEvent.modifierFlags.contains(.option)
        let folder = pane.folder
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []
        for provider in providers where provider.canLoadObject(ofClass: URL.self) {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url, url.isFileURL {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            FileJobs.shared.bring(urls, to: folder, move: !copy) { new in
                model.reloadAll()
                if !new.isEmpty { pane.after(new) }
            }
        }
        return true
    }
}

struct NameCell: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject private var theme = Theme.shared
    @FocusState private var typing: Bool
    @State private var name = ""
    let item: FileItem
    let pane: PaneModel

    var body: some View {
        HStack(spacing: 7) {
            Image(nsImage: Icons.image(item)).resizable().frame(width: 18, height: 18)
            if model.renaming == item.url {
                TextField("Name", text: $name)
                    .textFieldStyle(.plain).font(.system(size: 13)).focused($typing)
                    .onAppear {
                        name = item.name
                        typing = true
                    }
                    .onSubmit {
                        FileJobs.shared.rename(item.url, to: name) { new in pane.after([new]) }
                        model.renaming = nil
                    }
                    .onExitCommand { model.renaming = nil }
                    .onChange(of: typing) { on in if !on && model.renaming == item.url { model.renaming = nil } }
            } else {
                Text(item.name).font(.system(size: 13)).foregroundColor(Ink.sand).lineLimit(1).truncationMode(.middle)
                if pane.isSearch {
                    Text(shortPlace).font(.system(size: 11)).foregroundColor(Ink.muted).lineLimit(1).truncationMode(.head)
                }
                Spacer(minLength: 0)
                if !item.mark.isEmpty {
                    Text(item.mark).font(.system(size: 10, weight: .heavy)).foregroundColor(theme.hot)
                        .help(["N": "New for git", "M": "Changed", "A": "Added", "D": "Deleted", "!": "Conflict", "•": "Changes inside"][item.mark] ?? "")
                }
            }
        }
        .opacity(item.name.hasPrefix(".") ? 0.6 : 1)
    }

    private var shortPlace: String {
        let place = item.url.deletingLastPathComponent().path
        return place.hasPrefix(pane.folder.path) ? String(place.dropFirst(pane.folder.path.count)) : place
    }
}

/// Where you are. Every part is a button.
struct PathBar: View {
    @EnvironmentObject var model: FilesModel
    @ObservedObject var pane: PaneModel

    private var parts: [(String, URL)] {
        var list: [(String, URL)] = []
        var at = pane.folder
        while at.path != "/" && list.count < 40 {
            if at.path == Walker.home.path {
                list.append(("Home", at))
                return list.reversed()
            }
            list.append((at.lastPathComponent, at))
            at = at.deletingLastPathComponent()
        }
        list.append(("Mac", URL(fileURLWithPath: "/")))
        return list.reversed()
    }

    var body: some View {
        HStack(spacing: 6) {
            Button { pane.back() } label: { Image(systemName: "chevron.left") }.disabled(!pane.canGoBack).accessibilityLabel("Back")
            Button { pane.on() } label: { Image(systemName: "chevron.right") }.disabled(!pane.canGoOn).accessibilityLabel("Forward")
            Button { pane.up() } label: { Image(systemName: "chevron.up") }.disabled(!pane.canGoUp).accessibilityLabel("Up")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                        if i > 0 { Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundColor(Ink.muted) }
                        Button(part.0) { pane.go(part.1) }
                            .buttonStyle(.plain).font(.system(size: 12.5, weight: i == parts.count - 1 ? .bold : .medium))
                            .foregroundColor(i == parts.count - 1 ? Ink.sand : Ink.muted)
                            .padding(.horizontal, 4).padding(.vertical, 3)
                    }
                }
            }
        }
        .buttonStyle(DropButton(size: 24))
    }
}
