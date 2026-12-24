import AppKit
import UniformTypeIdentifiers

/// One row in the list.
struct FileItem: Identifiable, Hashable {
    static let keys: Set<URLResourceKey> = [
        .nameKey, .isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey, .localizedTypeDescriptionKey,
    ]
    /// Not counted yet.
    static let unknown: Int64 = -1

    let url: URL
    let name: String
    let isFolder: Bool
    let isPackage: Bool
    var size: Int64
    let date: Date
    let kind: String
    /// What git says about it, one letter.
    var mark = ""

    var id: URL { url }
    /// Apps are folders too, but nobody wants to walk into them by accident.
    var opensInside: Bool { isFolder && !isPackage }

    init?(_ url: URL) {
        guard let info = try? url.resourceValues(forKeys: FileItem.keys) else { return nil }
        self.url = url
        name = info.name ?? url.lastPathComponent
        isFolder = info.isDirectory ?? false
        isPackage = info.isPackage ?? false
        size = isFolder ? FileItem.unknown : Int64(info.fileSize ?? 0)
        date = info.contentModificationDate ?? .distantPast
        kind = info.localizedTypeDescription ?? ""
    }

    static func size(_ bytes: Int64) -> String {
        bytes < 0 ? "–" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private static let dates: DateFormatter = {
        let form = DateFormatter()
        form.locale = Locale(identifier: "en_GB")
        form.dateFormat = "d MMM yyyy, HH:mm"
        return form
    }()

    var dateText: String { date == .distantPast ? "–" : FileItem.dates.string(from: date) }
}

/// Icons cost time, and most files of one kind share one.
enum Icons {
    private static let known = NSCache<NSString, NSImage>()

    static func image(_ item: FileItem) -> NSImage {
        let own = item.isFolder || item.url.pathExtension.isEmpty
        let key = (own ? item.url.path : "." + item.url.pathExtension.lowercased()) as NSString
        if let image = known.object(forKey: key) { return image }
        let image: NSImage
        if own {
            image = NSWorkspace.shared.icon(forFile: item.url.path)
        } else {
            image = NSWorkspace.shared.icon(for: UTType(filenameExtension: item.url.pathExtension) ?? .data)
        }
        known.setObject(image, forKey: key)
        return image
    }
}

/// Tells long work that nobody waits for it any more.
final class StopSign {
    private let lock = NSLock()
    private var stopped = false

    var isUp: Bool {
        lock.lock()
        defer { lock.unlock() }
        return stopped
    }

    func raise() {
        lock.lock()
        stopped = true
        lock.unlock()
    }
}
