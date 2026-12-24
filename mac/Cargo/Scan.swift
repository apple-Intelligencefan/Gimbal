import AppKit

/// One row in Cargo's list.
struct Thing: Identifiable, Hashable {
    let url: URL
    var name: String
    var isFolder: Bool
    var size: Int64
    var date: Date
    var line: String
    var verdict: Verdict
    /// A short word behind the name, such as "Intel".
    var chip = ""
    /// On another computer, so you can look and pack, but not delete.
    var far = false

    var id: URL { url }
    static func == (a: Thing, b: Thing) -> Bool { a.url == b.url && a.size == b.size && a.line == b.line && a.chip == b.chip && a.name == b.name }
    func hash(into hasher: inout Hasher) { hasher.combine(url) }

    init(_ url: URL, name: String? = nil, isFolder: Bool, size: Int64, date: Date, purpose: Purpose, chip: String = "", far: Bool = false) {
        self.url = url
        self.name = name ?? url.lastPathComponent
        self.isFolder = isFolder
        self.size = size
        self.date = date
        line = purpose.line
        verdict = purpose.verdict
        self.chip = chip
        self.far = far
    }
}

/// Everything one walk through your files finds out.
struct Survey {
    var totals: [Verdict: Int64] = [:]
    var files = 0
    var big: [Thing] = []
    var old: [Thing] = []
    var back: [Thing] = []
    /// Folders that macOS keeps closed until you allow it.
    var closed: [String] = []
}

enum Scan {
    static let keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .isRegularFileKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey, .addedToDirectoryDateKey]
    static let line = DispatchQueue(label: "local.gimbal.cargo.scan", qos: .utility)

    /// With Full Disk Access macOS shows everything. Without it, looking into some folders makes macOS ask again and again, so Cargo stays out.
    static let seesAll: Bool = {
        let path = Walker.home.appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db").path
        guard let file = FileHandle(forReadingAtPath: path) else { return false }
        try? file.close()
        return true
    }()
    static let private_ = [
        "Library/Containers", "Library/Group Containers", "Library/Daemon Containers", "Library/Mobile Documents", "Library/CloudStorage", "Library/Mail", "Library/Messages", "Library/Safari", "Library/Calendars", "Library/Reminders",
        "Library/Application Support/AddressBook", "Library/Application Support/MobileSync", "Library/Application Support/com.apple.TCC", "Library/Accounts", "Library/Biome", "Library/HomeKit", "Library/Suggestions",
        "Pictures/Photos Library.photoslibrary", "Music/Music", "Movies/TV", ".Trash",
    ]

    /// Goes through the home folder and the apps once, and never opens a file.
    static func survey(_ roots: [URL], atlas: Atlas, stop: StopSign, news: @escaping (Int) -> Void) -> Survey {
        var out = Survey()
        let shut = seesAll ? [] : Set(private_.map { atlas.home + "/" + $0 })
        let year = Date().addingTimeInterval(-365 * 86400)
        let mine = ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures"].map { atlas.home + "/" + $0 + "/" }
        struct Level { var verdict: Verdict; var bundle: Int; var item: Int }
        for root in roots {
            guard let walk = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, _ in true }) else { continue }
            let base = atlas.verdict(of: atlas.short(root.path))
            var levels = [Level(verdict: base, bundle: -1, item: -1)]
            // Things that count as one: an app or a photo library, and a folder that comes back as a whole.
            var bundles: [Thing] = [], items: [Thing] = []
            while let url = walk.nextObject() as? URL {
                if stop.isUp { return out }
                guard let info = try? url.resourceValues(forKeys: keys) else { continue }
                let depth = max(1, walk.level)
                if levels.count > depth { levels.removeLast(levels.count - depth) }
                let around = levels[levels.count - 1]
                if info.isDirectory == true {
                    let path = url.path
                    if shut.contains(path) {
                        out.closed.append(path)
                        walk.skipDescendants()
                        continue
                    }
                    var level = around
                    if around.bundle < 0 && around.item < 0 {
                        let about = atlas.about(path, isFolder: true)
                        level.verdict = about.verdict
                        let place = atlas.short(path)
                        if info.isPackage == true {
                            bundles.append(Thing(url, isFolder: true, size: 0, date: info.contentModificationDate ?? .distantPast, purpose: about))
                            level.bundle = bundles.count - 1
                        }
                        if about.verdict.isSafe && !Atlas.shelves.contains(place) {
                            items.append(Thing(url, isFolder: true, size: 0, date: info.contentModificationDate ?? .distantPast, purpose: about))
                            level.item = items.count - 1
                        }
                    }
                    while levels.count < depth { levels.append(around) }
                    levels.append(level)
                    continue
                }
                guard info.isRegularFile == true else { continue }
                out.files += 1
                if out.files % 5000 == 0 { news(out.files) }
                let size = Int64(info.totalFileAllocatedSize ?? info.fileSize ?? 0)
                out.totals[around.verdict, default: 0] += size
                if around.bundle >= 0 { bundles[around.bundle].size += size }
                if around.item >= 0 { items[around.item].size += size }
                guard around.bundle < 0, around.item < 0, size > 0 else { continue }
                let date = max(info.contentModificationDate ?? .distantPast, info.addedToDirectoryDate ?? .distantPast)
                let isBig = size >= 50_000_000, isOld = date < year && size >= 1_000_000
                let ext = url.pathExtension.lowercased()
                let isSpent = ["dmg", "pkg", "mpkg", "crdownload", "part", "partial", "download", "log", "exe", "msi", "ipsw"].contains(ext) || (Atlas.shelves.contains(atlas.short(url.deletingLastPathComponent().path)))
                guard isBig || isOld || isSpent else { continue }
                let path = url.path
                let thing = Thing(url, isFolder: false, size: size, date: date, purpose: atlas.about(path, isFolder: false))
                if isSpent && thing.verdict.isSafe { items.append(thing) }
                if isBig { out.big.append(thing) }
                if isOld && thing.verdict == .yours && mine.contains(where: { path.hasPrefix($0) }) && !usedLately(url, since: year) { out.old.append(thing) }
            }
            out.big += bundles.filter { $0.size >= 50_000_000 }
            out.back += items.filter { $0.size > 0 }
        }
        out.big = Array(out.big.sorted { $0.size > $1.size }.prefix(5000))
        out.old = Array(out.old.sorted { $0.size > $1.size }.prefix(20_000))
        out.back.sort { $0.size > $1.size }
        return out
    }

    /// Spotlight knows when you last opened something, also when you did not change it.
    private static func usedLately(_ url: URL, since date: Date) -> Bool {
        guard let item = MDItemCreateWithURL(nil, url as CFURL), let last = MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date else { return false }
        return last >= date
    }

    /// The rows of one folder. Sizes of folders come later.
    static func list(_ folder: URL, atlas: Atlas, hidden: Bool) throws -> [Thing] {
        let names = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: hidden ? [] : [.skipsHiddenFiles])
        return names.compactMap { url in
            guard let info = try? url.resourceValues(forKeys: keys) else { return nil }
            let isFolder = info.isDirectory == true
            let size = isFolder ? FileItem.unknown : Int64(info.totalFileAllocatedSize ?? info.fileSize ?? 0)
            return Thing(url, isFolder: isFolder, size: size, date: info.contentModificationDate ?? .distantPast, purpose: atlas.about(url.path, isFolder: isFolder))
        }
    }

    /// Every file below a folder, the biggest first. Says how many there really were.
    static func flat(_ folder: URL, atlas: Atlas, hidden: Bool, stop: StopSign, news: @escaping (Int) -> Void) -> ([Thing], Int) {
        let most = 30_000
        let shut = seesAll ? [] : Set(private_.map { atlas.home + "/" + $0 })
        guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys), options: hidden ? [] : [.skipsHiddenFiles], errorHandler: { _, _ in true }) else { return ([], 0) }
        var all: [(URL, Int64, Date)] = []
        var count = 0
        while let url = walk.nextObject() as? URL {
            if stop.isUp { return ([], 0) }
            guard let info = try? url.resourceValues(forKeys: keys) else { continue }
            if info.isDirectory == true {
                if shut.contains(url.path) { walk.skipDescendants() }
                continue
            }
            count += 1
            if count % 5000 == 0 { news(count) }
            all.append((url, Int64(info.totalFileAllocatedSize ?? info.fileSize ?? 0), info.contentModificationDate ?? .distantPast))
            // Only the biggest have to stay in memory.
            if all.count > most * 3 { all = Array(all.sorted { $0.1 > $1.1 }.prefix(most)) }
        }
        let rows = all.sorted { $0.1 > $1.1 }.prefix(most).map { Thing($0.0, isFolder: false, size: $0.1, date: $0.2, purpose: atlas.about($0.0.path, isFolder: false)) }
        return (rows, count)
    }

    /// The real name of an app, once for each ID.
    static let appName: (String) -> String? = {
        let lock = NSLock()
        var known: [String: String?] = [:]
        return { id in
            lock.lock()
            defer { lock.unlock() }
            if let name = known[id] { return name }
            let name = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") }
            known[id] = name
            return name
        }
    }()
}

/// An app on this Mac: for which chip it was made, and by whom.
struct AppInfo {
    let url: URL
    let id: String
    let version: String
    let chips: [String]
    /// No maker that Apple knows: you or Claude made it here.
    let isHomemade: Bool
    let fromStore: Bool

    init?(_ url: URL) {
        guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return nil }
        self.url = url
        self.id = id
        version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        chips = (bundle.executableArchitectures ?? []).compactMap { kind in
            switch kind.intValue {
            case NSBundleExecutableArchitectureX86_64: return "x86_64"
            case NSBundleExecutableArchitectureARM64: return "arm64"
            default: return nil
            }
        }
        fromStore = FileManager.default.fileExists(atPath: url.appendingPathComponent("Contents/_MASReceipt/receipt").path)
        isHomemade = !id.hasPrefix("com.apple.") && !fromStore && AppInfo.maker(url) == nil
    }

    /// The team that signed it, or nil.
    private static func maker(_ url: URL) -> String? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code = code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess else { return nil }
        return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
    }

    var chipTitle: String {
        if chips.contains("arm64") && chips.contains("x86_64") { return "Both Chips" }
        return chips.first.map(Chip.title) ?? ""
    }

    static func all(_ home: URL) -> [AppInfo] {
        var list: [AppInfo] = []
        for folder in [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")] {
            for url in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                if url.pathExtension == "app" {
                    if let app = AppInfo(url) { list.append(app) }
                } else if url.hasDirectoryPath && url.lastPathComponent != "Utilities" {
                    // Some makers put their apps in a folder of their own.
                    for inner in (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? [] where inner.pathExtension == "app" {
                        if let app = AppInfo(inner) { list.append(app) }
                    }
                }
            }
        }
        return list.sorted { $0.url.lastPathComponent.lowercased() < $1.url.lastPathComponent.lowercased() }
    }
}

/// A project that Claude made or worked on.
struct Project: Identifiable, Equatable {
    var folder: String
    var files: Int
    var bytes: Int64
    var date: Date
    var make: String?
    var title: String
    /// On the computer where your chats run.
    var far = false
    /// Files that Claude wrote itself.
    var made: [String] = []
    var apps: [String] = []

    var id: String { (far ? "far:" : "") + folder }
    var name: String { (folder as NSString).lastPathComponent }
}

/// What claude-made.pl answered.
struct ClaudeMade: Equatable {
    var projects: [Project] = []
    var loose: [(path: String, bytes: Int64, date: Date)] = []

    static func == (a: ClaudeMade, b: ClaudeMade) -> Bool { a.projects == b.projects && a.loose.map { $0.path } == b.loose.map { $0.path } }

    static func read(_ text: String, far: Bool) -> ClaudeMade {
        var out = ClaudeMade()
        var at: [String: Int] = [:]
        for row in text.split(separator: "\n") {
            let word = row.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            func number(_ i: Int) -> Int64 { word.count > i ? Int64(word[i]) ?? 0 : 0 }
            func day(_ i: Int) -> Date { Date(timeIntervalSince1970: Double(number(i))) }
            if word[0] == "project", word.count >= 7 {
                at[word[1]] = out.projects.count
                out.projects.append(Project(folder: word[1], files: Int(number(2)), bytes: number(3), date: day(4), make: word[5] == "-" ? nil : word[5], title: word[6], far: far))
            } else if word[0] == "file", word.count >= 5 {
                if let i = at[word[4]] { out.projects[i].made.append(word[1]) } else { out.loose.append((word[1], number(2), day(3))) }
            } else if word[0] == "app", word.count >= 3, let i = at[word[2]] {
                out.projects[i].apps.append(word[1])
            }
        }
        out.projects.sort { $0.date > $1.date }
        return out
    }

    static let script = Bundle.main.url(forResource: "claude-made", withExtension: "pl")

    /// Asks this Mac, or the computer where your chats run, over your own SSH login.
    static func ask(host: String?, apps: [String], script: URL? = ClaudeMade.script) -> ClaudeMade? {
        guard let script = script, let text = try? Data(contentsOf: script) else { return nil }
        let ids = apps.filter { !$0.isEmpty && $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") } }
        let run = Process(), out = Pipe()
        if let host = host {
            run.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            run.arguments = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=8", host, "perl - " + ids.joined(separator: " ")]
        } else {
            run.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
            run.arguments = [script.path] + ids
        }
        let into = Pipe()
        run.standardInput = host == nil ? FileHandle.nullDevice : into
        run.standardOutput = out
        run.standardError = FileHandle.nullDevice
        guard (try? run.run()) != nil else { return nil }
        if host != nil {
            DispatchQueue.global(qos: .utility).async {
                try? into.fileHandleForWriting.write(contentsOf: text)
                try? into.fileHandleForWriting.close()
            }
        }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        run.waitUntilExit()
        return run.terminationStatus == 0 ? read(String(decoding: data, as: UTF8.self), far: host != nil) : nil
    }

    /// The program that packs folders (from the home folder) without junk, and without keys unless you want them.
    static func packing(_ paths: [String], host: String?, keys: Bool, script: URL? = ClaudeMade.script) -> Source? {
        guard let script = script, let text = try? Data(contentsOf: script) else { return nil }
        let list = Data(paths.joined(separator: "\n").appending("\n").utf8)
        let words = ["--pack"] + (keys ? ["--keys"] : [])
        guard let host = host else { return .program("/usr/bin/perl", [script.path] + words, list) }
        return .program("/usr/bin/ssh", ["-o", "BatchMode=yes", "-o", "ConnectTimeout=8", host, "perl - " + words.joined(separator: " ")], text + Data("\n__END__\n".utf8) + list)
    }
}
