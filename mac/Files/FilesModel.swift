import AppKit
import SwiftUI

/// The big tools that open over the list.
enum Tool: Identifiable {
    case disk(URL), large(URL), twins(URL), rename([FileItem]), look(FileItem)

    var id: String {
        switch self {
        case .disk: return "disk"
        case .large: return "large"
        case .twins: return "twins"
        case .rename: return "rename"
        case .look: return "look"
        }
    }
}

struct Spot: Identifiable, Hashable {
    let title: String
    let symbol: String
    let url: URL
    var id: URL { url }
}

final class FilesModel: ObservableObject {
    @Published var settings: FileSettings
    @Published var panes: [PaneModel]
    @Published var active = 0
    @Published var tool: Tool?
    @Published var palette = false
    @Published var renaming: URL?
    @Published private(set) var disks: [Spot] = []

    static let spots: [Spot] = {
        let files = FileManager.default
        func find(_ place: FileManager.SearchPathDirectory) -> URL? { files.urls(for: place, in: .userDomainMask).first }
        var list = [Spot(title: "Home", symbol: "house.fill", url: Walker.home)]
        if let url = find(.desktopDirectory) { list.append(Spot(title: "Desktop", symbol: "menubar.dock.rectangle", url: url)) }
        if let url = find(.documentDirectory) { list.append(Spot(title: "Documents", symbol: "doc.fill", url: url)) }
        if let url = find(.downloadsDirectory) { list.append(Spot(title: "Downloads", symbol: "arrow.down.circle.fill", url: url)) }
        if let url = find(.picturesDirectory) { list.append(Spot(title: "Pictures", symbol: "photo.fill", url: url)) }
        if let url = find(.musicDirectory) { list.append(Spot(title: "Music", symbol: "music.note", url: url)) }
        if let url = find(.moviesDirectory) { list.append(Spot(title: "Movies", symbol: "film.fill", url: url)) }
        list.append(Spot(title: "Applications", symbol: "square.grid.3x3.fill", url: URL(fileURLWithPath: "/Applications")))
        return list
    }()

    var pane: PaneModel { panes[min(active, panes.count - 1)] }

    init(example folder: URL) {
        settings = FileSettings()
        panes = [PaneModel(folder)]
    }

    init() {
        let config = Store.load()
        Theme.shared.adopt(config)
        settings = config.parts.files
        let last = UserDefaults.standard.string(forKey: "folder").map { URL(fileURLWithPath: $0) }
        let start = last.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil } ?? Walker.home
        panes = [PaneModel(start)]
        if config.parts.files.twoPanes { panes.append(PaneModel(Walker.home)) }
        readDisks()
        DistributedNotificationCenter.default().addObserver(forName: GB.configChanged, object: nil, queue: .main) { [weak self] note in
            if note.object as? String != String(getpid()) { self?.adopt(Store.load()) }
        }
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.readDisks() }
        }
    }

    private func readDisks() {
        let keys: [URLResourceKey] = [.volumeLocalizedNameKey, .volumeIsLocalKey, .volumeIsRootFileSystemKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        disks = urls.map { url in
            let info = try? url.resourceValues(forKeys: Set(keys))
            let symbol = info?.volumeIsLocal == false ? "network" : (info?.volumeIsRootFileSystem == true ? "internaldrive.fill" : "externaldrive.fill")
            return Spot(title: info?.volumeLocalizedName ?? url.lastPathComponent, symbol: symbol, url: url)
        }
    }

    private func adopt(_ config: Config) {
        Theme.shared.adopt(config)
        settings = config.parts.files
        settle()
    }

    /// Changes one of the switches, here and in the launcher.
    func change(_ edit: (inout FileSettings) -> Void) {
        edit(&settings)
        let new = settings
        _ = Store.change { config in
            config.parts.files.hidden = new.hidden
            config.parts.files.sizes = new.sizes
            config.parts.files.twoPanes = new.twoPanes
            config.parts.files.gitMarks = new.gitMarks
            config.parts.files.preview = new.preview
        }
        settle()
    }

    private func settle() {
        if settings.twoPanes && panes.count == 1 { panes.append(PaneModel(pane.folder)) }
        if !settings.twoPanes && panes.count > 1 {
            panes = [pane]
            active = 0
        }
        panes.forEach { $0.adopt(settings) }
    }

    // MARK: What the menu and the keys do

    func reloadAll() { panes.forEach { if !$0.isSearch { $0.load() } } }

    func newFolder() {
        let pane = self.pane
        FileJobs.shared.newFolder(in: pane.folder) { [weak self] url in
            pane.after([url])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self?.renaming = url.standardizedFileURL }
        }
    }

    func duplicate() { FileJobs.shared.bring(pane.picked.map { $0.url }, to: pane.folder, move: false) { [pane] new in pane.after(new) } }

    func rename() {
        let list = pane.picked
        if list.count == 1 { renaming = list[0].url } else if list.count > 1 { tool = .rename(list) }
    }

    func look() {
        if case .look = tool {
            tool = nil
        } else if let first = pane.picked.first {
            tool = .look(first)
        }
    }

    /// Brings what you chose to the other side.
    func toOtherPane(move: Bool) {
        guard panes.count > 1 else { return }
        let from = pane, to = panes[1 - active]
        FileJobs.shared.bring(from.picked.map { $0.url }, to: to.folder, move: move) { new in
            to.after(new)
            from.load()
        }
    }

    func terminal() {
        let app = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        NSWorkspace.shared.open([pane.folder], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    func copyPath() {
        let paths = pane.picked.isEmpty ? [pane.folder.path] : pane.picked.map { $0.url.path }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(paths.joined(separator: "\n"), forType: .string)
        FileJobs.shared.message = paths.count == 1 ? "The path is on your clipboard." : "\(paths.count) paths are on your clipboard."
    }
}
