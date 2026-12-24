import AppKit
import SwiftUI

/// One folder on the screen, with where you were before.
final class PaneModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published private(set) var folder: URL
    @Published private(set) var items: [FileItem] = []
    @Published var chosen: Set<URL> = []
    @Published var order = [KeyPathComparator(\FileItem.name, comparator: String.StandardComparator.localizedStandard)] {
        didSet { if order != oldValue { items = sorted(items) } }
    }
    @Published private(set) var trouble: String?
    @Published private(set) var branch = ""
    /// The words you search for. Empty shows the folder itself.
    @Published var query = "" { didSet { if query != oldValue { searchSoon() } } }
    @Published private(set) var searching = false

    private var past: [URL] = []
    private var next: [URL] = []
    private var stop = StopSign()
    private var watch: DispatchSourceFileSystemObject?
    private var soon: DispatchWorkItem?
    private var counted: [URL: (Date, Int64)] = [:]
    private var settings = FileSettings()

    var canGoBack: Bool { !past.isEmpty }
    var canGoOn: Bool { !next.isEmpty }
    var canGoUp: Bool { folder.path != "/" }
    var picked: [FileItem] { items.filter { chosen.contains($0.id) } }
    var isSearch: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    init(_ folder: URL) {
        self.folder = folder
        settings = Store.load().parts.files
        load()
    }

    func adopt(_ new: FileSettings) {
        guard new != settings else { return }
        let again = new.hidden != settings.hidden || new.sizes != settings.sizes || new.gitMarks != settings.gitMarks
        settings = new
        if again { load() }
    }

    // MARK: Going places

    func go(_ url: URL) {
        let target = url.standardizedFileURL
        guard target != folder else { return }
        past.append(folder)
        next = []
        show(target)
    }

    func back() {
        guard let last = past.popLast() else { return }
        next.append(folder)
        show(last, choosing: folder)
    }

    func on() {
        guard let new = next.popLast() else { return }
        past.append(folder)
        show(new)
    }

    func up() {
        guard canGoUp else { return }
        let from = folder
        go(folder.deletingLastPathComponent())
        chosen = [from]
    }

    private func show(_ url: URL, choosing: URL? = nil) {
        folder = url
        chosen = choosing.map { [$0] } ?? []
        if query.isEmpty { load() } else { query = "" }
        UserDefaults.standard.set(url.path, forKey: "folder")
    }

    // MARK: Reading

    func load() {
        soon?.cancel()
        stop.raise()
        stop = StopSign()
        searching = false
        watchFolder()
        let here = folder, sign = stop, hidden = settings.hidden
        Walker.line.async { [weak self] in
            var list: [FileItem] = []
            var wrong: String?
            do {
                let urls = try FileManager.default.contentsOfDirectory(
                    at: here, includingPropertiesForKeys: Array(FileItem.keys), options: hidden ? [] : [.skipsHiddenFiles])
                list = urls.compactMap { FileItem($0.standardizedFileURL) }
            } catch {
                wrong = error.localizedDescription
            }
            if sign.isUp { return }
            DispatchQueue.main.async {
                guard let self = self, !sign.isUp else { return }
                self.trouble = wrong
                self.branch = ""
                self.items = self.sorted(list.map { item in
                    var item = item
                    // A size from before, as long as the folder itself did not change.
                    if item.isFolder, let known = self.counted[item.url], known.0 == item.date { item.size = known.1 }
                    return item
                })
                self.chosen.formIntersection(self.items.map { $0.id })
                if self.settings.sizes && !Walker.isTouchy(here) { self.countSizes() }
                if self.settings.gitMarks { self.readMarks() }
            }
        }
    }

    /// Folders first, then the way you sorted.
    private func sorted(_ list: [FileItem]) -> [FileItem] {
        let all = list.sorted(using: order)
        return all.filter { $0.opensInside } + all.filter { !$0.opensInside }
    }

    func countSizes() {
        let open = items.filter { $0.isFolder && $0.size == FileItem.unknown }.map { $0.url }
        let sign = stop
        Walker.sizes(of: open, stop: sign) { [weak self] url, size in
            guard let self = self, !sign.isUp, let i = self.items.firstIndex(where: { $0.url == url }) else { return }
            self.items[i].size = size
            self.counted[url] = (self.items[i].date, size)
        }
    }

    private func readMarks() {
        let here = folder, sign = stop
        GitMarks.read(here) { [weak self] branch, marks in
            guard let self = self, !sign.isUp, self.folder == here, !self.isSearch else { return }
            self.branch = branch
            guard !marks.isEmpty else { return }
            self.items = self.items.map { item in
                var item = item
                item.mark = marks[item.name] ?? ""
                return item
            }
        }
    }

    /// Reads the folder again when something in it changes.
    private func watchFolder() {
        watch?.cancel()
        watch = nil
        let file = Darwin.open(folder.path, O_EVTONLY)
        guard file >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: file, eventMask: [.write, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in self?.reloadSoon() }
        source.setCancelHandler { close(file) }
        source.resume()
        watch = source
    }

    private func reloadSoon() {
        guard !isSearch else { return }
        soon?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.load() }
        soon = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    // MARK: Searching

    private func searchSoon() {
        soon?.cancel()
        guard isSearch else {
            load()
            return
        }
        let work = DispatchWorkItem { [weak self] in self?.search() }
        soon = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    private func search() {
        stop.raise()
        stop = StopSign()
        let sign = stop
        items = []
        chosen = []
        trouble = nil
        searching = true
        Walker.search(folder, for: query, hidden: settings.hidden, stop: sign) { [weak self] found, done in
            guard let self = self, !sign.isUp else { return }
            if !found.isEmpty { self.items = self.sorted(self.items + found) }
            if done { self.searching = false }
        }
    }

    // MARK: Doing

    func open(_ list: [FileItem]) {
        if list.count == 1, let one = list.first, one.opensInside {
            go(one.url)
            return
        }
        // Opening a hundred things by accident is no fun.
        guard list.count <= 20 else {
            FileJobs.shared.message = "That is a lot at once. Choose 20 items or fewer."
            return
        }
        list.forEach { NSWorkspace.shared.open($0.url) }
    }

    func copyPicked() {
        let list = picked.map { $0.url as NSURL }
        guard !list.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(list)
    }

    func paste(move: Bool) {
        let files = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        FileJobs.shared.bring(files, to: folder, move: move) { [weak self] new in self?.after(new) }
    }

    func after(_ new: [URL]) {
        load()
        let names = Set(new.map { $0.standardizedFileURL })
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self = self else { return }
            let here = names.intersection(self.items.map { $0.id })
            if !here.isEmpty { self.chosen = here }
        }
    }

    func trashPicked() {
        FileJobs.shared.trash(picked.map { $0.url }) { [weak self] in
            if self?.isSearch == true { self?.search() } else { self?.load() }
        }
    }

    deinit {
        stop.raise()
        watch?.cancel()
    }
}
