import AppKit

enum Room: String, CaseIterable, Identifiable {
    case overview, all, big, old, back, apps, made, claude, kept, pack, unpack

    var id: String { rawValue }

    private var info: (String, String, String) {
        switch self {
        case .overview: return ("Overview", "square.grid.2x2.fill", "Your Mac in one look.")
        case .all: return ("All Files", "folder.fill", "Every file and folder, and what it is for.")
        case .big: return ("Biggest", "arrow.up.left.and.arrow.down.right", "Everything over 50 MB.")
        case .old: return ("Not Used For A Year", "clock.fill", "Your own files that you did not open or change for a year.")
        case .back: return ("Safe To Throw Away", "leaf.fill", "Leftovers, and copies that apps make again by themselves.")
        case .apps: return ("Apps", "square.grid.3x3.fill", "Your apps, and for which chip they were made.")
        case .made: return ("Made By Claude", "sparkles", "Apps, projects and files that Claude made for you.")
        case .claude: return ("Claude's Own Files", "bubble.left.and.bubble.right.fill", "Chats, memory, skills and settings.")
        case .kept: return ("Kept", "star.fill", "What you marked. It cannot go to the Trash by accident.")
        case .pack: return ("Pack", "shippingbox.fill", "Put the good things on a disk for your next Mac.")
        case .unpack: return ("Unpack", "shippingbox.and.arrow.backward.fill", "On the new Mac: bring everything home.")
        }
    }

    var title: String { info.0 }
    var symbol: String { info.1 }
    var line: String { info.2 }
    var isList: Bool { ![.overview, .pack, .unpack].contains(self) }
}

/// Work that takes a while: what it is doing now and how far it is.
struct Work: Equatable {
    var title: String
    var line = ""
    /// Below zero means nobody knows how long it takes.
    var part = -1.0
}

/// One line on the Pack page.
struct Wish: Identifiable {
    let id: String
    let group: Crate.Group
    let title: String
    let line: String
    var on: Bool
    var bytes: Int64 = FileItem.unknown
    let places: [String]
    var crate: Crate
    var source: (Bool) -> Source?
}

final class CargoModel: ObservableObject {
    static let day: DateFormatter = {
        let form = DateFormatter()
        form.locale = Locale(identifier: "en_GB")
        form.dateFormat = "d MMM yyyy"
        return form
    }()

    @Published var settings = CargoSettings()
    @Published private(set) var room = Room.overview
    @Published private(set) var rows: [Thing] = []
    /// Changes whenever the list itself does, so the table knows when to read again.
    @Published private(set) var stamp = 0
    @Published private(set) var chosen: Set<URL> = []
    @Published var sweeping = false
    @Published private(set) var folder: URL
    @Published private(set) var flat = false
    @Published private(set) var flatCount = 0
    @Published var search = "" { didSet { if oldValue != search { show() } } }
    @Published private(set) var trouble: String?
    @Published private(set) var loading = false
    @Published private(set) var survey: Survey?
    @Published private(set) var counted = 0
    @Published private(set) var here: ClaudeMade?
    @Published private(set) var there: ClaudeMade?
    @Published private(set) var askedThere = false
    @Published private(set) var apps: [AppInfo] = []
    @Published var notes = CargoNotes()
    @Published var review: [Thing]?
    // Packing and unpacking
    @Published var wishes: [Wish] = []
    @Published var keys = false
    @Published var target: URL?
    @Published private(set) var work: Work?
    @Published private(set) var packed: (folder: URL, manifest: Manifest, trouble: [String])?
    @Published private(set) var found: (folder: URL, manifest: Manifest)?
    @Published var leave: Set<Int> = []
    @Published private(set) var landed: [Int: Landing] = [:]
    @Published private(set) var failed: [Int: String] = [:]

    let home: URL
    let atlas: Atlas
    private let isExample: Bool
    private var all: [Thing] = []
    private var order = (key: "size", up: false)
    private var stop = StopSign()
    private var surveyStop = StopSign()
    private var workStop = StopSign()
    private var chosenIndexes = IndexSet()
    private let line = DispatchQueue(label: "local.gimbal.cargo.work", qos: .userInitiated)

    /// The computer where your chats run, when that is not this Mac.
    var host: String? {
        if isExample { return "sam@server" }
        guard settings.server else { return nil }
        let typed = config.parts.gadgets.aiHost.trimmingCharacters(in: .whitespaces)
        let host = typed.isEmpty ? GB.updateHost : typed
        return AIUsage.goodHost(host) ? host : nil
    }
    var hostName: String { host.map { String($0.split(separator: "@").last ?? "") } ?? "" }
    private var config = Config()

    init() {
        home = Walker.home
        folder = Walker.home
        atlas = Atlas(home: Walker.home.path, appName: Scan.appName)
        isExample = false
        config = Store.load()
        Theme.shared.adopt(config)
        settings = config.parts.cargo
        notes = CargoNotes.load()
        DistributedNotificationCenter.default().addObserver(forName: GB.configChanged, object: nil, queue: .main) { [weak self] note in
            guard let self = self, note.object as? String != String(getpid()) else { return }
            self.config = Store.load()
            Theme.shared.adopt(self.config)
            self.settings = self.config.parts.cargo
        }
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.lookForPack() }
        }
        lookForPack()
    }

    /// For the pictures: a home folder of its own, and nothing real.
    init(example home: URL) {
        self.home = home
        folder = home
        atlas = Atlas(home: home.path)
        isExample = true
    }

    func pretend(survey: Survey?, here: ClaudeMade?, there: ClaudeMade?, notes: CargoNotes = CargoNotes()) {
        self.survey = survey
        self.here = here
        self.there = there
        self.notes = notes
        askedThere = true
    }

    func pretend(rows: [Thing], choose: Int) {
        all = rows
        show()
        choose_(rows: IndexSet(0..<min(choose, self.rows.count)))
    }

    func pretend(found manifest: Manifest, landed: [Int: Landing]) {
        found = (home, manifest)
        self.landed = landed
    }

    func change(_ edit: (inout CargoSettings) -> Void) {
        edit(&settings)
        let new = settings
        guard !isExample else { return }
        _ = Store.change { config in
            config.parts.cargo.speed = new.speed
            config.parts.cargo.hidden = new.hidden
        }
    }

    func faster(_ yes: Bool) { change { $0.speed = Sweep.step($0.speed, faster: yes) } }

    // MARK: Going around

    func go(_ room: Room) {
        self.room = room
        if !search.isEmpty { search = "" }
        load()
    }

    func enter(_ folder: URL) {
        self.folder = folder.standardizedFileURL
        flat = false
        room = .all
        if !search.isEmpty { search = "" }
        load()
    }

    func up() { if folder.path != "/" { enter(folder.deletingLastPathComponent()) } }

    func toggleFlat() {
        flat.toggle()
        load()
    }

    func open(_ thing: Thing) {
        guard !thing.far else { return }
        if thing.isFolder && thing.url.pathExtension != "app" { enter(thing.url) } else { NSWorkspace.shared.open(thing.url) }
    }

    func load() {
        stop.raise()
        let sign = StopSign()
        stop = sign
        trouble = nil
        loading = false
        guard !isExample || room == .all else { return fill() }
        switch room {
        case .overview: if survey == nil { look() }
        case .all: loadFolder(sign)
        case .big, .old, .back:
            if survey == nil { look() }
            fill()
        case .apps: loadApps(sign) { self.fill() }
        case .made:
            fill()
            askClaude()
        case .claude: loadClaude(sign)
        case .kept: fill()
        case .pack:
            askClaude()
            wish()
        case .unpack: lookForPack()
        }
    }

    private func background(_ sign: StopSign, _ work: @escaping () -> Void) { Scan.line.async { if !sign.isUp { work() } } }

    private func loadFolder(_ sign: StopSign) {
        let folder = self.folder, atlas = self.atlas, hidden = settings.hidden, flat = self.flat
        loading = true
        counted = 0
        // Not in the line behind the survey, which can take a minute.
        DispatchQueue.global(qos: .userInitiated).async {
            if flat {
                let (rows, count) = Scan.flat(folder, atlas: atlas, hidden: hidden, stop: sign) { n in DispatchQueue.main.async { if !sign.isUp { self.counted = n } } }
                DispatchQueue.main.async {
                    guard !sign.isUp else { return }
                    self.flatCount = count
                    self.finish(rows)
                }
                return
            }
            let result = Result { try Scan.list(folder, atlas: atlas, hidden: hidden) }
            DispatchQueue.main.async {
                guard !sign.isUp else { return }
                switch result {
                case .success(let rows):
                    self.finish(rows)
                    self.count(rows.filter { $0.isFolder }.map { $0.url }, sign)
                case .failure(let error):
                    self.trouble = error.localizedDescription
                    self.finish([])
                }
            }
        }
    }

    private func finish(_ rows: [Thing]) {
        loading = false
        all = rows
        show()
    }

    private func count(_ folders: [URL], _ sign: StopSign) {
        Walker.sizes(of: folders.filter { !Walker.isTouchy($0) }, stop: sign) { url, size in
            guard !sign.isUp, let i = self.all.firstIndex(where: { $0.url == url }) else { return }
            self.all[i].size = size
            // Many folders finish in the same moment. One new list for all of them is enough.
            if !self.waiting {
                self.waiting = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.waiting = false
                    if !sign.isUp && !self.sweeping { self.show() }
                }
            }
        }
    }
    private var waiting = false

    /// One walk through everything, for the overview and the lists that come from it.
    func look() {
        guard !isExample else { return }
        surveyStop.raise()
        let sign = StopSign()
        surveyStop = sign
        counted = 0
        let roots = [home, URL(fileURLWithPath: "/Applications")], atlas = self.atlas
        background(sign) {
            let new = Scan.survey(roots, atlas: atlas, stop: sign) { n in DispatchQueue.main.async { if !sign.isUp { self.counted = n } } }
            DispatchQueue.main.async {
                guard !sign.isUp else { return }
                self.survey = new
                if [.big, .old, .back].contains(self.room) { self.fill() }
            }
        }
    }

    private func loadApps(_ sign: StopSign, then: @escaping () -> Void) {
        let home = self.home
        DispatchQueue.global(qos: .userInitiated).async {
            let list = AppInfo.all(home)
            DispatchQueue.main.async {
                self.apps = list
                if !sign.isUp { then() }
            }
        }
    }

    /// Both computers are asked once. The button at the top asks again.
    func askClaude(again: Bool = false) {
        guard !isExample, again || (here == nil && !askedThere) else { return }
        askedThere = false
        let host = self.host
        loadApps(StopSign()) {
            let ids = self.apps.filter { $0.isHomemade }.map { $0.id }
            DispatchQueue.global(qos: .userInitiated).async {
                let near = ClaudeMade.ask(host: nil, apps: ids) ?? ClaudeMade()
                DispatchQueue.main.async {
                    self.here = near
                    self.renew()
                }
                let far = host.flatMap { ClaudeMade.ask(host: $0, apps: ids) }
                DispatchQueue.main.async {
                    self.there = far
                    self.askedThere = true
                    self.renew()
                }
            }
        }
    }

    private func renew() {
        if room == .made { fill() }
        if room == .pack && work == nil { wish() }
    }

    /// Everything of Claude on this Mac.
    private func loadClaude(_ sign: StopSign) {
        let atlas = self.atlas, home = self.home
        loading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let files = FileManager.default
            var urls: [URL] = []
            func add(_ place: String) {
                let url = place.hasPrefix("~") ? home.appendingPathComponent(String(place.dropFirst(2))) : URL(fileURLWithPath: place)
                if files.fileExists(atPath: url.path) { urls.append(url.standardizedFileURL) }
            }
            for inner in [".claude", "Library/Application Support/Claude"] {
                urls += (try? files.contentsOfDirectory(at: home.appendingPathComponent(inner), includingPropertiesForKeys: nil)) ?? []
            }
            for (place, purpose) in Atlas.places where purpose.verdict == .claude || place.lowercased().contains("claude") {
                if place != "~/.claude" && place != "~/Library/Application Support/Claude" && !place.contains("Gimbal") { add(place) }
            }
            let caches = home.appendingPathComponent("Library/Caches")
            urls += ((try? files.contentsOfDirectory(at: caches, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix("com.anthropic.") || $0.lastPathComponent.hasPrefix("claude") }
            // Spotlight knows where you gave Claude instructions for one project.
            for path in ClaudeMade.lines("/usr/bin/mdfind", ["-onlyin", home.path, "kMDItemFSName == 'CLAUDE.md'"]) {
                add(path)
                let folder = (path as NSString).deletingLastPathComponent
                if folder != home.path { for name in [".claude", ".mcp.json", "CLAUDE.local.md"] { add(folder + "/" + name) } }
            }
            var seen = Set<String>()
            let rows = urls.filter { seen.insert($0.path).inserted }.compactMap { url -> Thing? in
                guard let info = try? url.resourceValues(forKeys: Scan.keys) else { return nil }
                let isFolder = info.isDirectory == true
                let inProject = url.lastPathComponent == "CLAUDE.md" && url.deletingLastPathComponent().path != home.appendingPathComponent(".claude").path
                let name = inProject || url.lastPathComponent == ".claude" ? url.deletingLastPathComponent().lastPathComponent + "/" + url.lastPathComponent : nil
                return Thing(url, name: name, isFolder: isFolder, size: isFolder ? FileItem.unknown : Int64(info.totalFileAllocatedSize ?? 0), date: info.contentModificationDate ?? .distantPast, purpose: atlas.about(url.path, isFolder: isFolder))
            }
            DispatchQueue.main.async {
                guard !sign.isUp else { return }
                self.finish(rows)
                self.count(rows.filter { $0.isFolder }.map { $0.url }, sign)
            }
        }
    }

    /// The lists that come from something Cargo already knows.
    private func fill() {
        switch room {
        case .big: all = survey?.big ?? []
        case .old: all = survey?.old ?? []
        case .back: all = survey?.back ?? []
        case .apps: all = apps.map(row)
        case .made: all = madeRows()
        case .kept:
            all = notes.kept.compactMap { place in
                let url = place.hasPrefix("~/") ? home.appendingPathComponent(String(place.dropFirst(2))) : URL(fileURLWithPath: place)
                guard let info = try? url.resourceValues(forKeys: Scan.keys) else { return nil }
                let isFolder = info.isDirectory == true
                return Thing(url, isFolder: isFolder, size: isFolder ? FileItem.unknown : Int64(info.fileSize ?? 0), date: info.contentModificationDate ?? .distantPast, purpose: atlas.about(url.path, isFolder: isFolder))
            }
            show()
            count(all.filter { $0.isFolder }.map { $0.url }, stop)
            return
        default: break
        }
        show()
    }

    private func row(_ app: AppInfo) -> Thing {
        let who = app.isHomemade ? (app.id.hasPrefix("local.gimbal") ? "Made by Claude. " : "Made at home, not by a company. ") : (app.fromStore ? "From the App Store. " : "")
        let chip = app.chips.contains("arm64") ? "Runs on Intel and Apple chips." : (app.chips.isEmpty ? "" : "Only for Intel. A new Mac needs a new version.")
        let info = try? app.url.resourceValues(forKeys: [.contentModificationDateKey])
        let isApple = app.id.hasPrefix("com.apple.")
        return Thing(app.url, name: FileManager.default.displayName(atPath: app.url.path).replacingOccurrences(of: ".app", with: ""), isFolder: true, size: FileItem.unknown,
                     date: info?.contentModificationDate ?? .distantPast, purpose: Purpose(who + chip, isApple ? .system : (app.isHomemade ? .claude : .app)), chip: app.chips.contains("arm64") ? "" : app.chipTitle)
    }

    private func madeRows() -> [Thing] {
        var rows: [Thing] = []
        let known = Set((here?.projects ?? []).flatMap { $0.apps } + (there?.projects ?? []).flatMap { $0.apps })
        for app in apps where app.isHomemade {
            let maker = ((here?.projects ?? []) + (there?.projects ?? [])).first { $0.apps.contains(app.id) }
            var thing = row(app)
            thing.verdict = .claude
            thing.line = maker.map { "An app Claude made. It comes from \($0.name)\($0.far ? " on \(hostName)" : "")." } ?? (app.id.hasPrefix("local.gimbal") || known.contains(app.id) ? "An app Claude made." : "An app made at home, maybe by Claude.")
            thing.chip = app.chipTitle
            rows.append(thing)
        }
        for project in (here?.projects ?? []) + (there?.projects ?? []) {
            let how = project.make == nil ? "" : ", can be made again"
            let what = project.title.isEmpty ? "A project" : project.title
            rows.append(Thing(URL(fileURLWithPath: project.folder), isFolder: true, size: project.bytes, date: project.date, purpose: Purpose("\(what). \(project.files) files\(how).", .claude), chip: project.far ? "On \(hostName)" : "", far: project.far))
        }
        for (made, far) in [(here, false), (there, true)] {
            for one in made?.loose ?? [] {
                let about = atlas.about(one.path, isFolder: false)
                rows.append(Thing(URL(fileURLWithPath: one.path), isFolder: false, size: one.bytes, date: one.date, purpose: Purpose("Claude made or changed it. " + about.line, .claude), chip: far ? "On \(hostName)" : "", far: far))
            }
        }
        return rows
    }

    // MARK: The list

    private func show() {
        let words = search.lowercased().split(separator: " ").map(String.init)
        var list = words.isEmpty ? all : all.filter { thing in
            let text = (thing.name + " " + thing.line).lowercased()
            return words.allSatisfy { text.contains($0) }
        }
        let up = order.up
        switch order.key {
        case "name": list.sort { ($0.name.localizedStandardCompare($1.name) == .orderedAscending) == up }
        case "line": list.sort { $0.line == $1.line ? $0.size > $1.size : ($0.line < $1.line) == up }
        case "date": list.sort { up ? $0.date < $1.date : $0.date > $1.date }
        default: list.sort { up ? $0.size < $1.size : $0.size > $1.size }
        }
        rows = list
        stamp += 1
        chosen.formIntersection(Set(all.map { $0.url }))
        chosenIndexes = IndexSet(rows.indices.filter { chosen.contains(rows[$0].url) })
    }

    func sort(by key: String, up: Bool) {
        order = (key, up)
        show()
    }

    var chosenRows: IndexSet { chosenIndexes }
    var picked: [Thing] { chosenIndexes.compactMap { $0 < rows.count ? rows[$0] : nil } }
    var pickedSize: Int64 { picked.reduce(0) { $0 + max(0, $1.size) } }

    func choose(_ rows: IndexSet) {
        guard rows != chosenIndexes else { return }
        choose_(rows: rows)
    }

    private func choose_(rows: IndexSet) {
        chosenIndexes = rows
        chosen = Set(rows.compactMap { $0 < self.rows.count ? self.rows[$0].url : nil })
    }

    /// The glide and the quick buttons step over what has to stay.
    func mayPick(_ thing: Thing) -> Bool { thing.far || (!notes.keeps(place(of: thing)) && atlas.mustStay(thing.url.path) == nil) }

    func pick(_ test: (Thing) -> Bool) { choose_(rows: IndexSet(rows.indices.filter { test(rows[$0]) && !rows[$0].far && mayPick(rows[$0]) })) }
    func pickNone() { choose_(rows: IndexSet()) }

    func pickSame(as thing: Thing) {
        let ext = thing.url.pathExtension.lowercased()
        pick { $0.isFolder == thing.isFolder && (ext.isEmpty ? $0.line == thing.line : $0.url.pathExtension.lowercased() == ext) }
    }

    func place(of thing: Thing) -> String { thing.far ? thing.url.path : atlas.short(thing.url.path) }

    func icon(_ thing: Thing) -> NSImage {
        if thing.far || isExample {
            return NSImage(systemSymbolName: thing.isFolder ? "folder.fill" : "doc.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 13, weight: .medium).applying(.init(paletteColors: [NSColor(Theme.shared.warm)]))) ?? NSImage()
        }
        guard let item = FileItem(thing.url) else { return NSImage() }
        return Icons.image(item)
    }

    func chip(_ thing: Thing) -> String {
        if !thing.far {
            let place = self.place(of: thing)
            if notes.kept.contains(place) { return "★" }
            if notes.isPacked(place) { return "Packed" }
        }
        return thing.chip
    }

    func color(_ verdict: Verdict) -> NSColor {
        switch verdict {
        case .claude: return NSColor(Theme.shared.warm)
        case .important: return NSColor(Theme.shared.hot)
        case .yours: return Palette.sand
        case .app: return NSColor(red: 0.45, green: 0.62, blue: 0.86, alpha: 1)
        case .leftover, .remake: return NSColor(red: 0.5, green: 0.76, blue: 0.47, alpha: 1)
        case .system: return NSColor(white: 0.45, alpha: 1)
        }
    }

    // MARK: What the buttons do

    func showInFinder() { NSWorkspace.shared.activateFileViewerSelecting(picked.filter { !$0.far }.map { $0.url }) }

    func copyPaths() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(picked.map { $0.url.path }.joined(separator: "\n"), forType: .string)
        FileJobs.shared.message = "Copied."
    }

    func toggleKeep() {
        let places = picked.filter { !$0.far }.map { place(of: $0) }
        guard !places.isEmpty else { return }
        if places.allSatisfy({ notes.kept.contains($0) }) { notes.kept.removeAll { places.contains($0) } } else { notes.kept += places.filter { !notes.kept.contains($0) } }
        if !isExample { notes.save() }
        if room == .kept { fill() } else { stamp += 1 }
    }

    /// Never at once: first you see what it is.
    func askTrash() {
        let list = picked.filter { !$0.far }
        guard !list.isEmpty, FileJobs.shared.busy == nil else { return }
        let fine = list.filter { mayPick($0) }
        guard !fine.isEmpty else {
            let first = list[0]
            FileJobs.shared.message = notes.keeps(place(of: first)) ? "\(first.name) has your Keep mark, or something in it has." : (atlas.mustStay(first.url.path) ?? "This stays.")
            return
        }
        review = fine
    }

    var hasPack: Bool { !notes.packs.isEmpty }
    /// In the review: things worth a second look.
    func isLoose(_ thing: Thing) -> Bool { hasPack && !thing.verdict.isSafe && thing.verdict != .app && !notes.isPacked(place(of: thing)) }

    static func isShared(_ url: URL) -> Bool { FileManager.default.isUbiquitousItem(at: url) || url.path.contains("/Library/CloudStorage/") }

    func trash() {
        guard let list = review else { return }
        review = nil
        // Asked again on purpose: time went by while you looked.
        let urls = list.filter { mayPick($0) }.map { $0.url }
        FileJobs.shared.trash(urls) {
            let gone = Set(urls.filter { !FileManager.default.fileExists(atPath: $0.path) })
            self.drop(gone)
        }
    }

    private func drop(_ gone: Set<URL>) {
        all.removeAll { gone.contains($0.url) }
        chosen.subtract(gone)
        survey?.big.removeAll { gone.contains($0.url) }
        survey?.old.removeAll { gone.contains($0.url) }
        survey?.back.removeAll { gone.contains($0.url) }
        apps.removeAll { gone.contains($0.url) }
        show()
    }

    func undo() {
        FileJobs.shared.undo { [weak self] in
            guard let self = self else { return }
            if [.big, .old, .back, .overview].contains(self.room) { self.survey = nil }
            self.load()
        }
    }

    static func fullAccess() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") { NSWorkspace.shared.open(url) }
    }

    // MARK: Pack

    /// Makes the list of what can come along. What you switched stays switched.
    func wish() {
        guard !isExample, work == nil else { return }
        let before = Dictionary(uniqueKeysWithValues: wishes.map { ($0.id, ($0.on, $0.bytes)) })
        var list: [Wish] = []
        var next = 1
        let files = FileManager.default, home = self.home
        func add(_ id: String, _ group: Crate.Group, _ title: String, _ line: String, on: Bool, place: String, inside: String, bytes: Int64 = FileItem.unknown, places: [String], make: String? = nil, chips: [String]? = nil, project: String? = nil, _ source: @escaping (Bool) -> Source?) {
            let old = before[id]
            let plain = String(title.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }.prefix(40))
            let crate = Crate(id: next, title: title, group: group, place: place, inside: inside, file: String(format: "%03d ", next) + plain + ".tar", make: make, chips: chips, project: project)
            list.append(Wish(id: id, group: group, title: title, line: line, on: old?.0 ?? on, bytes: bytes >= 0 ? bytes : (old?.1 ?? bytes), places: places, crate: crate, source: source))
            next += 1
        }
        func path(_ place: String) -> String { String(place.dropFirst(2)) }
        func exists(_ inner: String) -> Bool { files.fileExists(atPath: home.appendingPathComponent(inner).path) }

        let projects = (here?.projects ?? []) + (there?.projects ?? [])
        for app in apps where app.isHomemade && !app.id.hasPrefix("local.gimbal") {
            let place = atlas.short(app.url.path), base = app.url.deletingLastPathComponent(), name = app.url.lastPathComponent
            let maker = projects.first { $0.apps.contains(app.id) }
            add("app:" + place, .made, app.url.deletingPathExtension().lastPathComponent, "An app, for \(app.chipTitle.isEmpty ? "any Mac" : app.chipTitle)" + (maker.map { ". Made in \($0.name)" } ?? ""), on: true, place: place, inside: name, places: [place], chips: app.chips, project: maker?.name) { _ in .here(base, name, without: []) }
        }
        for project in here?.projects ?? [] {
            let place = atlas.short(project.folder)
            guard place.hasPrefix("~/") else { continue }
            add("project:" + place, .made, project.name, project.title.isEmpty ? "\(project.files) files" : project.title, on: true, place: place, inside: path(place), bytes: project.bytes, places: [place], make: project.make) { ClaudeMade.packing([path(place)], host: nil, keys: $0) }
        }
        let loose = (here?.loose ?? []).map { atlas.short($0.path) }.filter { $0.hasPrefix("~/") && !$0.hasPrefix("~/.claude/") && !$0.hasPrefix("~/Library/") }
        if !loose.isEmpty {
            add("loose", .made, "Loose Files", "\(loose.count) files that Claude made or changed", on: true, place: "~", inside: "*", bytes: (here?.loose ?? []).reduce(0) { $0 + $1.bytes }, places: loose) { ClaudeMade.packing(loose.map(path), host: nil, keys: $0) }
        }
        if let host = host, let there = there {
            // The home folder over there is in front of every path.
            let base = there.projects.first?.folder ?? there.loose.first?.path ?? ""
            let far = base.split(separator: "/").prefix(2).joined(separator: "/").count + 2
            for project in there.projects {
                let inside = String(project.folder.dropFirst(far))
                add("far:" + project.folder, .made, project.name, "On \(hostName)" + (project.title.isEmpty ? "" : ": \(project.title)"), on: false, place: "~/Claude Projects/" + project.name, inside: inside, bytes: project.bytes, places: [], make: project.make) { ClaudeMade.packing([inside], host: host, keys: $0) }
            }
        }

        if exists(".claude/projects") {
            add("chats", .claude, "Chats And Memory", "Every chat, and what Claude remembers about you", on: true, place: "~/.claude/projects", inside: ".claude/projects", places: ["~/.claude/projects"]) { _ in .here(home, ".claude/projects", without: []) }
        }
        let own = ["CLAUDE.md", "settings.json", "settings.local.json", "keybindings.json", "skills", "commands", "agents", "mods", "dev-mods", "plugins", "hooks", "output-styles", "plans", "todos", "tasks", "uploads", "history.jsonl", "file-history"].map { ".claude/" + $0 }.filter(exists)
        if !own.isEmpty {
            add("claude", .claude, "Skills, Instructions And Settings", "Skills, commands, mods, plugins and your own rules", on: true, place: "~", inside: "*", places: own.map { "~/" + $0 }) { ClaudeMade.packing(own, host: nil, keys: $0) }
        }
        let tools = [".claude.json", "Library/Application Support/Claude/claude_desktop_config.json", "Library/Application Support/Claude/Claude Extensions"].filter(exists)
        if !tools.isEmpty {
            add("tools", .claude, "Connected Tools", "This can hold keys and logins, so only for a disk that nobody else uses", on: false, place: "~", inside: "*", places: tools.map { "~/" + $0 }) { _ in ClaudeMade.packing(tools, host: nil, keys: true) }
        }
        if exists("Library/Application Support/Gimbal/config.json") {
            let parts = ["config.json", "cargo.json"].map { "Library/Application Support/Gimbal/" + $0 }.filter(exists)
            add("gimbal", .gimbal, "Gimbal And Its Settings", "Gimbal itself, for Intel and Apple chips, and how you set it up", on: true, place: "~", inside: "*", places: parts.map { "~/" + $0 }) { _ in ClaudeMade.packing(parts, host: nil, keys: true) }
        }
        for place in notes.kept {
            let url = place.hasPrefix("~/") ? home.appendingPathComponent(path(place)) : URL(fileURLWithPath: place)
            guard files.fileExists(atPath: url.path), place.hasPrefix("~/") || (place.hasPrefix("/Applications/") && place.hasSuffix(".app")) else { continue }
            let base = place.hasPrefix("~/") ? home : URL(fileURLWithPath: "/Applications"), inside = place.hasPrefix("~/") ? path(place) : url.lastPathComponent
            add("kept:" + place, .kept, url.lastPathComponent, place, on: true, place: place, inside: inside, places: [place], chips: url.pathExtension == "app" ? AppInfo(url)?.chips : nil) { _ in .here(base, inside, without: []) }
        }
        for (name, on) in [("Desktop", true), ("Documents", true), ("Pictures", false), ("Music", false), ("Movies", false), ("Downloads", false)] where exists(name) {
            add("folder:" + name, .folder, name, Atlas.places["~/" + name]?.line ?? "", on: on, place: "~/" + name, inside: name, places: ["~/" + name]) { _ in .here(home, name, without: []) }
        }
        wishes = list
        weigh()
    }

    private func weigh() {
        for wish in wishes where wish.bytes < 0 && !wish.places.isEmpty {
            let urls = wish.places.map { $0.hasPrefix("~/") ? home.appendingPathComponent(String($0.dropFirst(2))) : URL(fileURLWithPath: $0) }
            let id = wish.id
            Scan.line.async {
                let total = urls.reduce(Int64(0)) { sum, url in
                    let info = try? url.resourceValues(forKeys: Scan.keys)
                    return sum + (info?.isDirectory == true ? max(0, Walker.size(of: url, stop: StopSign())) : Int64(info?.fileSize ?? 0))
                }
                DispatchQueue.main.async { if let i = self.wishes.firstIndex(where: { $0.id == id }) { self.wishes[i].bytes = total } }
            }
        }
    }

    /// Something inside a folder that already comes along does not have to come twice.
    static func plan(_ wishes: [Wish]) -> [Wish] {
        let on = wishes.filter { $0.on }
        let whole = on.filter { ($0.group == .folder || $0.group == .kept) && $0.places.count == 1 }
        return on.filter { wish in
            guard wish.places.count == 1, wish.crate.make == nil else { return true }
            return !whole.contains { $0.id != wish.id && wish.places[0].hasPrefix($0.places[0] + "/") }
        }
    }

    var planSize: Int64 { CargoModel.plan(wishes).reduce(0) { $0 + max(0, $1.bytes) } }

    static func disks() -> [URL] {
        let keys: [URLResourceKey] = [.volumeIsRootFileSystemKey, .volumeIsReadOnlyKey, .volumeIsLocalKey]
        return (FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []).filter { url in
            let info = try? url.resourceValues(forKeys: Set(keys))
            return info?.volumeIsRootFileSystem != true && info?.volumeIsReadOnly != true
        }
    }

    func chooseTarget() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Pack Here"
        if panel.runModal() == .OK { target = panel.url }
    }

    private func report(_ work: Work) { DispatchQueue.main.async { if self.work != nil { self.work = work } } }

    func pack() {
        guard work == nil, let target = target else { return }
        let plan = CargoModel.plan(wishes), keys = self.keys, home = self.home
        let total = max(1, plan.reduce(Int64(0)) { $0 + max(0, $1.bytes) })
        let info = try? target.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey, .volumeMaximumFileSizeKey])
        // Disks from elsewhere only answer the plain question.
        let room = max(info?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(info?.volumeAvailableCapacity ?? 0))
        if room > 0 && room < total + total / 20 {
            FileJobs.shared.message = "This needs \(FileItem.size(total)), and the disk has \(FileItem.size(room)) free."
            return
        }
        if let most = info?.volumeMaximumFileSize, most > 0, let big = plan.first(where: { $0.bytes > Int64(most) }) {
            FileJobs.shared.message = "\(big.title) is too big for how this disk is formatted. ExFAT or APFS can hold it."
            return
        }
        let sign = StopSign()
        workStop = sign
        packed = nil
        work = Work(title: "Packing", part: 0)
        let away = NSWorkspace.shared.beginActivityForCargo("Packing")
        let toGet = apps.filter { !$0.isHomemade && !$0.id.hasPrefix("com.apple.") }.map { FileManager.default.displayName(atPath: $0.url.path).replacingOccurrences(of: ".app", with: "") + ($0.fromStore ? " (App Store)" : "") }
        let gimbal = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        line.async {
            let files = FileManager.default
            var trouble: [String] = []
            var folder = target.appendingPathComponent("Gimbal Cargo " + CargoModel.day.string(from: Date()))
            folder = FileJobs.shared.free(folder)
            var manifest = Manifest(home: home.path, chip: Chip.name, system: ProcessInfo.processInfo.operatingSystemVersionString, gimbal: GB.version, apps: toGet)
            do {
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
                var done: Int64 = 0
                for wish in plan {
                    if sign.isUp { throw CargoTrouble.say("Stopped.") }
                    self.report(Work(title: wish.title, line: "Copying and checking", part: Double(done) / Double(total)))
                    do {
                        guard let source = wish.source(keys) else { throw CargoTrouble.say("\(wish.title) has no way to be packed.") }
                        var last = Date.distantPast
                        let start = done
                        manifest.crates.append(try Packer.fill(wish.crate, from: source, in: folder, stop: sign) { bytes in
                            guard Date().timeIntervalSince(last) > 0.15 else { return }
                            last = Date()
                            self.report(Work(title: wish.title, line: "\(FileItem.size(start + bytes)) of \(FileItem.size(total))", part: min(1, Double(start + bytes) / Double(total))))
                        })
                    } catch {
                        if sign.isUp { throw error }
                        // One thing that fails does not stop the rest, but you do hear it.
                        trouble.append(error.localizedDescription)
                    }
                    done += max(0, wish.bytes)
                }
                if plan.contains(where: { $0.group == .gimbal }), gimbal.lastPathComponent == "Gimbal.app" {
                    self.report(Work(title: "Gimbal", line: "Almost done", part: 1))
                    let zip = Process()
                    zip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                    zip.arguments = ["-c", "-k", "--keepParent", gimbal.path, folder.appendingPathComponent("Gimbal.zip").path]
                    let started = (try? zip.run()) != nil
                    if started { zip.waitUntilExit() }
                    if !started || zip.terminationStatus != 0 { trouble.append("Gimbal itself is not in the pack. Get it again on the new Mac.") }
                }
                try CargoModel.startHere(manifest).write(to: folder.appendingPathComponent("Start Here.txt"), atomically: true, encoding: .utf8)
                // Written last: a pack without this list is not finished.
                try manifest.write(folder)
            } catch {
                trouble.append(error.localizedDescription)
                if manifest.crates.isEmpty || sign.isUp { try? files.removeItem(at: folder) }
            }
            let end = manifest
            let finished = files.fileExists(atPath: folder.appendingPathComponent(Manifest.name).path)
            DispatchQueue.main.async {
                NSWorkspace.shared.endActivityForCargo(away)
                self.work = nil
                guard finished else {
                    FileJobs.shared.message = trouble.last ?? "Nothing was packed."
                    return
                }
                self.packed = (folder, end, trouble)
                let good = Set(end.crates.map { $0.id })
                let holds = plan.filter { good.contains($0.crate.id) }.flatMap { $0.places }
                self.notes.packs.removeAll { $0.place == folder.path }
                self.notes.packs.append(CargoNotes.Pack(place: folder.path, date: end.made, bytes: end.crates.reduce(0) { $0 + $1.bytes }, holds: holds))
                self.notes.save()
                self.stamp += 1
            }
        }
    }

    func stopWork() { workStop.raise() }

    func packAgain() {
        packed = nil
        wish()
    }

    static func startHere(_ manifest: Manifest) -> String {
        """
        GIMBAL CARGO, packed \(day.string(from: manifest.made))

        On the new Mac:
        1. Double-click Gimbal.zip and drag Gimbal to Applications.
        2. Open Gimbal. If macOS does not want to open it: System Settings, Privacy & Security, Open Anyway.
        3. Add Cargo in Gimbal, open it and choose Unpack.

        Nothing on the new Mac is ever replaced. If two different files have one name, you get both.
        Log in to Claude again on the new Mac. Your login is not in this pack.
        Keep this folder to yourself: your chats and files are in it.

        In this pack:
        \(manifest.crates.map { "  " + $0.title + ($0.note.map { " (" + $0 + ")" } ?? "") }.joined(separator: "\n"))

        Install these again, so you get the newest version for the chip of the new Mac:
        \(manifest.apps.map { "  " + $0 }.joined(separator: "\n"))

        """
    }

    // MARK: Unpack

    /// A pack on a disk that you connect shows up by itself.
    func lookForPack() {
        guard !isExample, work == nil, landed.isEmpty else { return }
        if let found = found, FileManager.default.fileExists(atPath: found.folder.path) { return }
        found = nil
        let disks = CargoModel.disks()
        guard !disks.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            for disk in disks {
                let folders = (try? FileManager.default.contentsOfDirectory(at: disk, includingPropertiesForKeys: nil)) ?? []
                for folder in folders.filter({ $0.lastPathComponent.hasPrefix("Gimbal Cargo") }).sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) {
                    guard let manifest = Manifest.read(folder) else { continue }
                    DispatchQueue.main.async { if self.found == nil { self.found = (folder, manifest) } }
                    return
                }
            }
        }
    }

    func choosePack() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Open Pack"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        guard let manifest = Manifest.read(folder) else {
            FileJobs.shared.message = "There is no finished pack in \(folder.lastPathComponent)."
            return
        }
        landed = [:]
        failed = [:]
        leave = []
        found = (folder, manifest)
    }

    /// An Intel app is left out when its project comes along and can make a new one.
    static func canMakeAgain(_ crate: Crate, _ manifest: Manifest, chip: String) -> Crate? {
        guard !crate.fits(chip), let project = crate.project else { return nil }
        return manifest.crates.first { $0.title == project && $0.make != nil }
    }

    func unpack() {
        guard work == nil, let (folder, manifest) = found else { return }
        let crates = manifest.crates.filter { !leave.contains($0.id) && landed[$0.id] == nil && CargoModel.canMakeAgain($0, manifest, chip: Chip.name) == nil }
        guard !crates.isEmpty else { return }
        let sign = StopSign(), home = self.home
        workStop = sign
        work = Work(title: "Unpacking", part: 0)
        let away = NSWorkspace.shared.beginActivityForCargo("Unpacking")
        line.async {
            for (i, crate) in crates.enumerated() where !sign.isUp {
                self.report(Work(title: crate.title, line: "Checking and copying", part: Double(i) / Double(crates.count)))
                let result = Result { () throws -> Landing in
                    // Your own settings are what you want here. The fresh ones step aside, they are not thrown away.
                    for file in [Store.file, CargoNotes.file] where crate.group == .gimbal && FileManager.default.fileExists(atPath: file.path) {
                        let aside = file.deletingPathExtension().lastPathComponent + " (Before Cargo).json"
                        try FileManager.default.moveItem(at: file, to: FileJobs.shared.free(file.deletingLastPathComponent().appendingPathComponent(aside)))
                    }
                    return try Unpacker.land(crate, from: folder, manifest: manifest, home: home, stop: sign)
                }
                DispatchQueue.main.async {
                    switch result {
                    case .success(let landing): self.landed[crate.id] = landing
                    case .failure(let error): self.failed[crate.id] = error.localizedDescription
                    }
                    if crate.group == .gimbal {
                        // Without a name behind it, every part of Gimbal reads the settings again, this one too.
                        DistributedNotificationCenter.default().postNotificationName(GB.configChanged, object: "cargo", userInfo: nil, deliverImmediately: true)
                        self.notes = CargoNotes.load()
                    }
                }
            }
            DispatchQueue.main.async {
                NSWorkspace.shared.endActivityForCargo(away)
                self.work = nil
            }
        }
    }

    /// Opens Terminal with a script that first shows what it will do.
    func makeAgain(_ crate: Crate) {
        let folder = crate.target(home).path
        guard let make = crate.make else { return }
        if make.hasSuffix(".xcodeproj") {
            NSWorkspace.shared.open(URL(fileURLWithPath: folder).appendingPathComponent(make))
            return
        }
        guard let text = Again.script(crate.title, in: folder, make: make) else { return }
        let file = Store.folder.appendingPathComponent("Make Again.command")
        do {
            try FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
            try text.write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
            NSWorkspace.shared.open(file)
        } catch {
            FileJobs.shared.message = error.localizedDescription
        }
    }

    func copyQuestion(_ crate: Crate) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Again.question(crate.title, crate.target(home).path, crate.make), forType: .string)
        FileJobs.shared.message = "Copied. Paste it in Claude."
    }
}

/// Keeps the Mac awake while files travel.
extension NSWorkspace {
    func beginActivityForCargo(_ why: String) -> NSObjectProtocol { ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: why) }
    func endActivityForCargo(_ token: NSObjectProtocol) { ProcessInfo.processInfo.endActivity(token) }
}

extension ClaudeMade {
    /// What a small command answers, one line at a time.
    static func lines(_ program: String, _ words: [String]) -> [String] {
        let run = Process(), out = Pipe()
        run.executableURL = URL(fileURLWithPath: program)
        run.arguments = words
        run.standardInput = FileHandle.nullDevice
        run.standardOutput = out
        run.standardError = FileHandle.nullDevice
        guard (try? run.run()) != nil else { return [] }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        run.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
    }
}
