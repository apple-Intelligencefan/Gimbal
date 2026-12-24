import AppKit

/// Puts the wallpaper on every display and every Space, and changes it when you asked for that.
final class WallPart: NSObject, PartHost {
    private var settings = WallpaperSettings()
    private var watches: [(NotificationCenter, NSObjectProtocol)] = []
    private var clock: Timer?
    private let brush = DispatchQueue(label: "local.gimbal.wallpaper", qos: .utility)
    /// What every display should show. Another Space gets it as soon as you go there.
    private var wanted: [CGDirectDisplayID: URL] = [:]
    private var turn = 0

    private var folder: URL { Store.shared("Wallpapers") }
    private var before: URL { Store.shared("wallpaper-before.json") }
    private var changedAt: Date {
        get { UserDefaults.standard.object(forKey: "wallpaper-changed") as? Date ?? .distantPast }
        set { UserDefaults.standard.set(newValue, forKey: "wallpaper-changed") }
    }

    func apply(_ config: Config) {
        let old = settings
        settings = config.parts.wallpapers
        if watches.isEmpty { listen() }
        plan()
        if old.shuffle != settings.shuffle && settings.shuffle != .off { changedAt = Date() }
        show()
    }

    func stop() {
        clock?.invalidate()
        clock = nil
        watches.forEach { $0.0.removeObserver($0.1) }
        watches = []
        wanted = [:]
        turn += 1
        settings = WallpaperSettings()
        if !Stage.shared.leaving { bringBack() }
    }

    private func listen() {
        let space = NSWorkspace.shared.notificationCenter
        watches.append((space, space.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self, self.settings.everySpace else { return }
            self.hang()
        }))
        watches.append((space, space.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            if self.settings.shuffle == .wake { self.next() } else { self.look() }
        }))
        let all = DistributedNotificationCenter.default()
        let theme = Notification.Name("AppleInterfaceThemeChangedNotification")
        watches.append((all, all.addObserver(forName: theme, object: nil, queue: .main) { [weak self] _ in
            guard let self = self, self.settings.pairs else { return }
            self.show()
        }))
    }

    // MARK: Changing by itself

    private func plan() {
        clock?.invalidate()
        clock = nil
        guard settings.shuffle == .hour || settings.shuffle == .day else { return }
        let timer = Timer(timeInterval: 600, repeats: true) { [weak self] _ in self?.look() }
        timer.tolerance = 120
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }

    private func look() {
        let old = changedAt
        switch settings.shuffle {
        case .hour: if Date().timeIntervalSince(old) >= 3600 { next() }
        case .day: if !Calendar.current.isDateInToday(old) { next() }
        default: break
        }
    }

    func next() {
        var pool = settings.onlyFavorites && !settings.favorites.isEmpty ? settings.favorites : WallID.all.map { $0.text }
        pool.removeAll { $0 == settings.current }
        guard let new = pool.randomElement() else { return }
        changedAt = Date()
        Stage.shared.change { $0.parts.wallpapers.current = new }
    }

    // MARK: Showing it

    static var isDark: Bool { UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleInterfaceStyle"] as? String == "Dark" }

    private func show() {
        guard !settings.current.isEmpty else { return }
        remember()
        turn += 1
        let mine = turn
        guard var wall = WallID(settings.current) else {
            // A picture of your own.
            let url = URL(fileURLWithPath: settings.current)
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            wanted = Dictionary(NSScreen.screens.compactMap { screen in screen.number.map { ($0, url) } }, uniquingKeysWith: { a, _ in a })
            hang()
            return
        }
        if settings.pairs && wall.dark != WallPart.isDark { wall = wall.partner }
        let folder = self.folder
        for screen in NSScreen.screens {
            guard let number = screen.number else { continue }
            let scale = min(screen.backingScaleFactor, 3840 / screen.frame.width)
            let wide = Int(screen.frame.width * scale), high = Int(screen.frame.height * scale)
            let file = folder.appendingPathComponent("\(wall.text)-\(wide)x\(high).jpg")
            brush.async { [weak self] in
                if !FileManager.default.fileExists(atPath: file.path) {
                    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    // The memory for the drawing is free again right after.
                    let done = autoreleasepool { () -> Bool in
                        guard let image = Painter.image(wall, width: wide, height: high, fine: true) else { return false }
                        return Painter.write(image, to: file)
                    }
                    guard done else { return }
                }
                try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
                DispatchQueue.main.async {
                    guard let self = self, self.turn == mine else { return }
                    self.wanted[number] = file
                    self.hang()
                    self.tidy()
                }
            }
        }
    }

    private func hang() {
        for screen in NSScreen.screens {
            guard let number = screen.number, let file = wanted[number], NSWorkspace.shared.desktopImageURL(for: screen) != file else { continue }
            try? NSWorkspace.shared.setDesktopImageURL(file, for: screen, options: [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true,
            ])
        }
    }

    /// Keeps the drawings used last. A Space you have not opened for a while may still show an older one.
    private func tidy() {
        let folder = self.folder
        brush.async {
            guard let all = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
            let own = all.filter { $0.pathExtension == "jpg" }.map { url -> (URL, Date) in
                (url, (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast)
            }
            for old in own.sorted(by: { $0.1 > $1.1 }).dropFirst(16) { try? FileManager.default.removeItem(at: old.0) }
        }
    }

    // MARK: Your own wallpaper

    /// Writes down what you had before the first change, so switching this off brings it back.
    private func remember() {
        guard !FileManager.default.fileExists(atPath: before.path) else { return }
        var old: [String: String] = [:]
        for screen in NSScreen.screens {
            guard let number = screen.number, let url = NSWorkspace.shared.desktopImageURL(for: screen),
                  !url.path.hasPrefix(folder.path) else { continue }
            old["\(number)"] = url.path
        }
        guard !old.isEmpty, let data = try? Store.encode(old) else { return }
        try? FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
        try? data.write(to: before, options: .atomic)
    }

    private func bringBack() {
        guard let data = try? Data(contentsOf: before), let old = try? JSONDecoder().decode([String: String].self, from: data) else { return }
        for screen in NSScreen.screens {
            guard let number = screen.number, let path = old["\(number)"] ?? old.values.first,
                  FileManager.default.fileExists(atPath: path) else { continue }
            try? NSWorkspace.shared.setDesktopImageURL(URL(fileURLWithPath: path), for: screen, options: [:])
        }
        try? FileManager.default.removeItem(at: before)
    }
}

extension NSScreen {
    var number: CGDirectDisplayID? { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID }
}
