import CryptoKit
import Foundation

/// Goes through folders in the background. It only reads.
enum Walker {
    static let line = DispatchQueue(label: "local.gimbal.files.walk", qos: .utility, attributes: .concurrent)
    /// More than two at the same time makes a disk slower, not faster.
    private static let turns: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .utility
        return queue
    }()

    static let home = FileManager.default.homeDirectoryForCurrentUser

    /// macOS asks for permission when an app looks into these, so Gimbal does not do that by itself.
    static func isTouchy(_ folder: URL) -> Bool {
        let path = folder.standardizedFileURL.path
        return path == "/" || path == "/Users" || path == "/Volumes" || path == home.path || path.hasPrefix(home.path + "/Library")
            || (try? folder.resourceValues(forKeys: [.volumeIsLocalKey]))?.volumeIsLocal == false
    }

    private static let skipped = ["/Library/Containers", "/Library/Group Containers", "/Library/Mobile Documents", "/Library/CloudStorage"].map { home.path + $0 }

    /// What is really on the disk inside a folder.
    static func size(of folder: URL, stop: StopSign) -> Int64 {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let walk = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, _ in true }) else { return 0 }
        var total: Int64 = 0
        var count = 0
        for case let url as URL in walk {
            count += 1
            if count % 200 == 0 && stop.isUp { return FileItem.unknown }
            if skipped.contains(url.path) {
                walk.skipDescendants()
                continue
            }
            guard let info = try? url.resourceValues(forKeys: keys), info.isRegularFile == true else { continue }
            total += Int64(info.totalFileAllocatedSize ?? info.fileAllocatedSize ?? 0)
        }
        return total
    }

    static func sizes(of folders: [URL], stop: StopSign, found: @escaping (URL, Int64) -> Void) {
        for folder in folders {
            turns.addOperation {
                guard !stop.isUp else { return }
                let total = size(of: folder, stop: stop)
                guard total >= 0 else { return }
                DispatchQueue.main.async { found(folder, total) }
            }
        }
    }

    /// Every file or folder below this one with these words in its name.
    static func search(_ folder: URL, for text: String, hidden: Bool, stop: StopSign, found: @escaping ([FileItem], Bool) -> Void) {
        let words = text.lowercased().split(separator: " ").map(String.init)
        line.async {
            var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
            if !hidden { options.insert(.skipsHiddenFiles) }
            let walk = FileManager.default.enumerator(
                at: folder, includingPropertiesForKeys: Array(FileItem.keys), options: options, errorHandler: { _, _ in true })
            var part: [FileItem] = []
            var total = 0
            var last = Date()
            while let url = walk?.nextObject() as? URL {
                if stop.isUp { return }
                let name = url.lastPathComponent.lowercased()
                if words.allSatisfy({ name.contains($0) }), let item = FileItem(url) {
                    part.append(item)
                    total += 1
                }
                if !part.isEmpty && Date().timeIntervalSince(last) > 0.25 {
                    let send = part
                    part = []
                    last = Date()
                    DispatchQueue.main.async { found(send, false) }
                }
                if total >= 3000 { break }
            }
            let rest = part
            DispatchQueue.main.async { found(rest, true) }
        }
    }

    private static func files(_ folder: URL, atLeast: Int64, stop: StopSign, each: (URL, Int64, URLResourceValues) -> Void) {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .fileResourceIdentifierKey, .ubiquitousItemDownloadingStatusKey, .contentModificationDateKey]
        guard let walk = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }) else { return }
        for case let url as URL in walk {
            if stop.isUp { return }
            if skipped.contains(url.path) {
                walk.skipDescendants()
                continue
            }
            guard let info = try? url.resourceValues(forKeys: keys), info.isRegularFile == true,
                  let size = info.fileSize, Int64(size) >= atLeast else { continue }
            // Reading a file that is only in iCloud would download it.
            if let cloud = info.ubiquitousItemDownloadingStatus, cloud == .notDownloaded { continue }
            each(url, Int64(size), info)
        }
    }

    static func large(_ folder: URL, stop: StopSign, done: @escaping ([FileItem]) -> Void) {
        line.async {
            var list: [(URL, Int64)] = []
            files(folder, atLeast: 20_000_000, stop: stop) { url, size, _ in list.append((url, size)) }
            if stop.isUp { return }
            let top = list.sorted { $0.1 > $1.1 }.prefix(200).compactMap { FileItem($0.0) }
            DispatchQueue.main.async { done(top) }
        }
    }

    /// Files with exactly the same content. Compares sizes first, then a piece, and only then everything.
    static func twins(_ folder: URL, stop: StopSign, news: @escaping (String) -> Void, done: @escaping ([[FileItem]]) -> Void) {
        line.async {
            func say(_ text: String) { DispatchQueue.main.async { news(text) } }
            var sizes: [Int64: [URL]] = [:]
            var seen = Set<AnyHashable>()
            files(folder, atLeast: 50_000, stop: stop) { url, size, info in
                // Two names for one file on the disk are not a copy.
                if let id = info.fileResourceIdentifier as? NSObject, !seen.insert(AnyHashable(id)).inserted { return }
                sizes[size, default: []].append(url)
            }
            let maybe = sizes.filter { $0.value.count > 1 }.sorted { $0.key > $1.key }
            var groups: [[FileItem]] = []
            for (i, entry) in maybe.enumerated() {
                if stop.isUp { return }
                if i % 10 == 0 { say("Comparing \(i + 1) of \(maybe.count)") }
                var starts: [String: [URL]] = [:]
                for url in entry.value { if let print = fingerprint(url, whole: false, stop: stop) { starts[print, default: []].append(url) } }
                for same in starts.values where same.count > 1 {
                    var whole: [String: [URL]] = [:]
                    for url in same { if let print = fingerprint(url, whole: true, stop: stop) { whole[print, default: []].append(url) } }
                    for twins in whole.values where twins.count > 1 {
                        // The oldest is most likely the original.
                        groups.append(twins.compactMap { FileItem($0) }.sorted { $0.date < $1.date })
                    }
                }
            }
            if stop.isUp { return }
            let found = groups.filter { $0.count > 1 }.sorted { $0[0].size * Int64($0.count - 1) > $1[0].size * Int64($1.count - 1) }
            DispatchQueue.main.async { done(found) }
        }
    }

    private static func fingerprint(_ url: URL, whole: Bool, stop: StopSign) -> String? {
        guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        var hash = SHA256()
        while !stop.isUp {
            let more: Bool? = autoreleasepool {
                guard let data = try? file.read(upToCount: whole ? 1 << 20 : 1 << 16) else { return nil }
                hash.update(data: data)
                return !data.isEmpty
            }
            // read gives nil at the end of the file, and that is fine: everything before it was counted.
            if more != true || !whole { break }
        }
        return stop.isUp ? nil : hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
