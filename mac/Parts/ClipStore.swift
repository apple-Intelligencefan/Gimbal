import AppKit
import Combine
import CryptoKit
import Security

/// One thing you copied.
struct Clip: Codable, Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case text, link, color, picture, files
        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .text: return "text.alignleft"
            case .link: return "link"
            case .color: return "paintpalette.fill"
            case .picture: return "photo"
            case .files: return "doc.fill"
            }
        }

        var title: String {
            switch self {
            case .text: return "Text"
            case .link: return "Links"
            case .color: return "Colors"
            case .picture: return "Pictures"
            case .files: return "Files"
            }
        }
    }

    var id = UUID().uuidString
    var kind: Kind
    /// The text itself, or the paths of files, one on every line.
    var text = ""
    var app: String?
    var at = Date()
    var pinned = false
    /// A login code of a few digits. It is forgotten after ten minutes.
    var secret = false

    var title: String {
        switch kind {
        case .files:
            let names = paths.map { ($0 as NSString).lastPathComponent }
            return names.count > 1 ? "\(names.first ?? "") + \(names.count - 1)" : names.first ?? "File"
        case .picture: return text.isEmpty ? "Picture" : text
        default:
            let line = text.split(whereSeparator: { $0.isNewline }).first { !$0.allSatisfy { $0.isWhitespace } }
            return String((line ?? "").trimmingCharacters(in: .whitespaces).prefix(160))
        }
    }

    var paths: [String] { kind == .files ? text.components(separatedBy: "\n") : [] }

    static func kind(of text: String) -> Kind {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.range(of: "^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{3}|[0-9A-Fa-f]{8})$", options: .regularExpression) != nil { return .color }
        if !clean.contains(where: { $0.isWhitespace }), let url = URL(string: clean), let scheme = url.scheme?.lowercased(),
           ["http", "https", "mailto"].contains(scheme) { return .link }
        return .text
    }

    /// Four to eight digits, and nothing else.
    static func isCode(_ text: String) -> Bool {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
        return (4...8).contains(clean.count) && clean.allSatisfy { $0.isASCII && $0.isNumber }
    }
}

/// Locks the history, so other programs that read your files see nothing. The key is in the Keychain of this Mac.
enum ClipLock {
    private static let name = "Gimbal Clipboard"

    static let key: SymmetricKey? = {
        let find: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: name, kSecAttrAccount as String: "history",
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var found: CFTypeRef?
        let status = SecItemCopyMatching(find as CFDictionary, &found)
        if status == errSecSuccess, let data = found as? Data, data.count == 32 { return SymmetricKey(data: data) }
        // Only makes a new key when there really is none. After a refusal the history just stays in memory.
        guard status == errSecItemNotFound else { return nil }
        let new = SymmetricKey(size: .bits256)
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: name, kSecAttrAccount as String: "history",
            kSecValueData as String: new.withUnsafeBytes { Data($0) },
        ]
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess ? new : nil
    }()

    static func close(_ data: Data) -> Data? {
        key.flatMap { try? AES.GCM.seal(data, using: $0).combined }
    }

    static func open(_ data: Data) -> Data? {
        guard let key = key, let box = try? AES.GCM.SealedBox(combined: data) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }
}

/// The history of what you copied. It stays on this Mac.
final class ClipStore: ObservableObject {
    static let shared = ClipStore()
    @Published private(set) var items: [Clip] = []
    @Published private(set) var running = false
    private var settings = ClipboardSettings()
    private var timer: Timer?
    private var count = 0
    private var saving: DispatchWorkItem?
    private let disk = DispatchQueue(label: "local.gimbal.clips", qos: .utility)
    /// Pictures that were shown lately, so a list scrolls smoothly.
    private let shown = NSCache<NSString, NSImage>()

    private var file: URL { Store.shared("clipboard.locked") }
    private var pictures: URL { Store.shared("clipboard-pictures") }

    func start(_ new: ClipboardSettings) {
        settings = new
        guard !running else {
            tidy()
            return
        }
        running = true
        shown.countLimit = 24
        if let data = try? Data(contentsOf: file), let plain = ClipLock.open(data),
           let saved = try? JSONDecoder().decode([Clip].self, from: plain) { items = saved }
        tidy()
        count = NSPasteboard.general.changeCount
        beat()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if saving != nil { write() }
        running = false
        items = []
        shown.removeAllObjects()
    }

    /// macOS has no message for a new copy, so everybody has to look. Reading one number costs next to nothing.
    private func beat() {
        timer?.invalidate()
        let new = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in self?.look() }
        new.tolerance = 0.25
        RunLoop.main.add(new, forMode: .common)
        timer = new
    }

    func rest(_ asleep: Bool) {
        guard running else { return }
        if asleep {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            beat()
        }
    }

    private func look() {
        let board = NSPasteboard.general
        guard board.changeCount != count else { return }
        count = board.changeCount
        let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        if let app = app, settings.quietApps.contains(app) { return }
        let types = board.types ?? []
        // Password managers mark what they copy. Those marks are always respected.
        let hidden = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword"]
        if settings.skipPasswords && types.contains(where: { hidden.contains($0.rawValue) }) { return }

        if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            add(Clip(kind: .files, text: urls.map { $0.path }.joined(separator: "\n"), app: app))
        } else if let text = board.string(forType: .string), !text.allSatisfy({ $0.isWhitespace }) {
            guard text.utf8.count < 400_000 else { return }
            let secret = settings.forgetCodes && Clip.isCode(text)
            add(Clip(kind: Clip.kind(of: text), text: text, app: app, secret: secret))
            if secret { DispatchQueue.main.asyncAfter(deadline: .now() + 601) { [weak self] in self?.tidy() } }
        } else if settings.pictures, let data = board.data(forType: .png) ?? board.data(forType: .tiff) {
            guard data.count < 40_000_000, let rep = NSBitmapImageRep(data: data) else { return }
            let clip = Clip(kind: .picture, text: "\(rep.pixelsWide) × \(rep.pixelsHigh)", app: app)
            let place = pictures.appendingPathComponent(clip.id)
            disk.async { [weak self] in
                guard let png = rep.representation(using: .png, properties: [:]), let locked = ClipLock.close(png) else { return }
                try? FileManager.default.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
                guard (try? locked.write(to: place, options: .atomic)) != nil else { return }
                DispatchQueue.main.async { self?.add(clip) }
            }
        }
    }

    private func add(_ clip: Clip) {
        guard running else { return }
        var new = clip
        // Copying the same thing again moves it to the top.
        if clip.kind != .picture, let at = items.firstIndex(where: { $0.kind == clip.kind && $0.text == clip.text }) {
            new.pinned = items[at].pinned
            new.id = items[at].id
            items.remove(at: at)
        }
        items.insert(new, at: 0)
        tidy()
        save()
    }

    /// Takes away what is too old or too much. Pinned copies always stay.
    private func tidy() {
        let now = Date()
        var room = settings.keep
        let left = items.filter { clip in
            if clip.pinned { return true }
            if clip.secret && now.timeIntervalSince(clip.at) > 600 { return false }
            if settings.days > 0 && now.timeIntervalSince(clip.at) > Double(settings.days) * 86400 { return false }
            room -= 1
            return room >= 0
        }
        if left.count != items.count {
            drop(items.filter { old in !left.contains { $0.id == old.id } })
            items = left
            save()
        }
    }

    private func drop(_ clips: [Clip]) {
        let old = clips.filter { $0.kind == .picture }.map { pictures.appendingPathComponent($0.id) }
        disk.async { old.forEach { try? FileManager.default.removeItem(at: $0) } }
    }

    private func save() {
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.write() }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }

    private func write() {
        saving?.cancel()
        saving = nil
        let now = items, file = self.file
        disk.async {
            guard let plain = try? JSONEncoder().encode(now), let locked = ClipLock.close(plain) else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? locked.write(to: file, options: .atomic)
        }
    }

    // MARK: Using it

    private func pictureData(_ clip: Clip) -> Data? {
        (try? Data(contentsOf: pictures.appendingPathComponent(clip.id))).flatMap { ClipLock.open($0) }
    }

    func picture(_ clip: Clip) -> NSImage? {
        if let ready = shown.object(forKey: clip.id as NSString) { return ready }
        guard let image = pictureData(clip).flatMap({ NSImage(data: $0) }) else { return nil }
        shown.setObject(image, forKey: clip.id as NSString)
        return image
    }

    func copy(_ clip: Clip, plain: Bool = false) {
        let board = NSPasteboard.general
        board.clearContents()
        switch clip.kind {
        case .files where !plain: board.writeObjects(clip.paths.map { NSURL(fileURLWithPath: $0) })
        case .picture: if let data = pictureData(clip) { board.setData(data, forType: .png) }
        default: board.setString(clip.text, forType: .string)
        }
        // This copy is already in the list, so it only moves up.
        count = board.changeCount
        if let at = items.firstIndex(where: { $0.id == clip.id }) {
            var moved = items.remove(at: at)
            moved.at = Date()
            items.insert(moved, at: 0)
            save()
        }
    }

    func pin(_ clip: Clip) {
        guard let at = items.firstIndex(where: { $0.id == clip.id }) else { return }
        items[at].pinned.toggle()
        save()
    }

    func forget(_ clip: Clip) {
        drop([clip])
        items.removeAll { $0.id == clip.id }
        save()
    }

    func forgetAll() {
        drop(items.filter { !$0.pinned })
        items.removeAll { !$0.pinned }
        save()
    }
}
