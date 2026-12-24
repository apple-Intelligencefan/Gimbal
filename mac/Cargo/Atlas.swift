import Foundation

/// What may happen to a file or a folder.
enum Verdict: String, CaseIterable, Codable {
    case claude, important, yours, app, leftover, remake, system

    var title: String {
        switch self {
        case .claude: return "Claude"
        case .important: return "Important"
        case .yours: return "Yours"
        case .app: return "App"
        case .leftover: return "Leftover"
        case .remake: return "Comes Back"
        case .system: return "macOS"
        }
    }

    var line: String {
        switch self {
        case .claude: return "Claude made it or needs it."
        case .important: return "Hard or impossible to get back. Think twice."
        case .yours: return "Only you know if you still need it."
        case .app: return "You can install it again."
        case .leftover: return "It did its work. Usually safe to throw away."
        case .remake: return "Apps make it again when they need it."
        case .system: return "Your Mac needs it. Gimbal leaves it alone."
        }
    }

    /// Fine to throw away without thinking about it.
    var isSafe: Bool { self == .leftover || self == .remake }
}

struct Purpose: Equatable {
    let line: String
    let verdict: Verdict
    init(_ line: String, _ verdict: Verdict) {
        self.line = line
        self.verdict = verdict
    }
}

/// Knows what the files on a Mac are for. It only looks at names and places, so it is quick and never opens a file.
struct Atlas {
    let home: String
    /// The name of an app when you know its ID, or nil when it is not on this Mac.
    var appName: (String) -> String? = { _ in nil }

    // MARK: Places

    /// Places with their own story. "~" is your home folder.
    static let places: [String: Purpose] = {
        var all: [String: Purpose] = [:]
        func put(_ verdict: Verdict, _ rows: [(String, String)]) { for (place, line) in rows { all[place] = Purpose(line, verdict) } }
        put(.yours, [
            ("~", "Everything that is yours on this Mac."),
            ("~/Desktop", "What you see on your desktop."),
            ("~/Documents", "Your documents."),
            ("~/Downloads", "Everything you downloaded. Often full of things you used once."),
            ("~/Pictures", "Your pictures and the Photos library."),
            ("~/Music", "Your music, GarageBand and Logic projects."),
            ("~/Movies", "Your videos, iMovie and Final Cut projects."),
            ("~/Public", "What others on your network may see."),
            ("~/Sites", "Websites you keep on this Mac."),
            ("~/Library/Application Support", "What your apps remember: settings, saves and databases."),
            ("~/Library/Preferences", "The settings of every app, one small file each."),
            ("~/Library/Fonts", "Fonts you added yourself."),
            ("~/Library/Services", "Quick Actions you made or added."),
            ("~/Library/Scripts", "Scripts for the script menu."),
            ("~/Library/Workflows", "Automator workflows."),
            ("~/Library/Shortcuts", "Your shortcuts."),
            ("~/Library/ColorPickers", "Extra color pickers."),
            ("~/Library/Audio", "Plug-ins and sounds for music apps."),
            ("~/Library/Input Methods", "Extra keyboards and input methods."),
            ("~/Library/Screen Savers", "Screen savers you added."),
            ("~/Library/QuickLook", "Extra previews for the Finder."),
            ("~/Library/LaunchAgents", "Small helpers that start when you log in."),
            ("~/.config", "Settings of command line tools."),
            ("~/.zshrc", "Your Terminal settings."), ("~/.zprofile", "Your Terminal settings at login."),
            ("~/.bash_profile", "Terminal settings for bash."), ("~/.bashrc", "Terminal settings for bash."), ("~/.profile", "Terminal settings."),
            ("~/.gitconfig", "Your name and settings for git."), ("~/.vimrc", "Settings of the vim editor."),
            ("~/.zsh_history", "The commands you typed in Terminal."), ("~/.bash_history", "The commands you typed in Terminal."),
            ("~/.local", "Command line tools and their data."),
            ("~/.vscode", "Extensions of Visual Studio Code."), ("~/.cursor", "Settings and extensions of Cursor."),
            ("~/.docker", "Settings of Docker."), ("~/.ollama", "Local AI models. Big, and you can download them again."),
        ])
        put(.important, [
            ("~/Library/Keychains", "Your passwords and keys."),
            ("~/.ssh", "Your keys to log in to other computers."),
            ("~/.gnupg", "Your keys to sign and lock files."),
            ("~/.aws", "Keys for Amazon's cloud."), ("~/.kube", "Keys for servers."), ("~/.netrc", "Logins for command line tools."),
            ("~/Library/Mobile Documents", "iCloud Drive. What you delete here is gone on all your devices."),
            ("~/Library/CloudStorage", "Google Drive, OneDrive and others. What you delete here is gone everywhere."),
            ("~/Library/Messages", "Your messages and everything in them."),
            ("~/Library/Mail", "Your mail."),
            ("~/Library/Safari", "Bookmarks, history and tabs of Safari."),
            ("~/Library/Calendars", "Your calendars."),
            ("~/Library/Reminders", "Your reminders."),
            ("~/Library/Application Support/AddressBook", "Your contacts."),
            ("~/Library/Application Support/MobileSync", "Backups of your iPhone and iPad."),
            ("~/Library/Group Containers/group.com.apple.notes", "Your notes."),
            ("~/Library/Application Support/Google/Chrome", "Chrome with its bookmarks, passwords and extensions."),
            ("~/Library/Application Support/Firefox", "Firefox with its bookmarks and passwords."),
            ("~/Library/Application Support/minecraft", "Minecraft with all your worlds."),
        ])
        put(.remake, [
            ("~/Library/Caches", "Copies that apps keep to be faster."),
            ("~/Library/Logs", "Diaries that apps keep for when something breaks."),
            ("~/Library/Saved Application State", "Which windows were open."),
            ("~/Library/HTTPStorages", "Small files that websites left in apps."),
            ("~/Library/WebKit", "Website data of apps."),
            ("~/Library/Developer/Xcode/DerivedData", "What Xcode built. It builds it again."),
            ("~/Library/Developer/Xcode/iOS DeviceSupport", "Files for iPhones you connected to Xcode."),
            ("~/Library/Developer/CoreSimulator", "Pretend iPhones for Xcode."),
            ("~/.cache", "Copies that command line tools keep to be faster."),
            ("~/.npm", "Building blocks that npm downloaded before."),
            ("~/.gradle", "Building blocks for Android apps."),
            ("~/.cargo/registry", "Building blocks for Rust programs."),
            ("~/.node-gyp", "Files to build parts for Node."),
            ("~/.Trash", "What you threw away. Empty it to get the space back."),
            ("~/.DS_Store", "How the Finder shows this folder."),
        ])
        put(.app, [
            ("/Applications", "The apps on this Mac."), ("~/Applications", "Apps for only you, such as web apps from Chrome."),
            ("/Applications/Utilities", "Apple's small helper apps."),
            ("/opt/homebrew", "Homebrew and everything you installed with it."), ("/usr/local", "Tools that apps and Homebrew installed."),
        ])
        put(.system, [
            ("/", "Your whole Mac."), ("/System", "macOS itself."), ("/Library", "Parts that apps and macOS share between everyone on this Mac."),
            ("/Users", "The home folders of everyone on this Mac."), ("/Users/Shared", "Files that everyone on this Mac can use."),
            ("/Volumes", "Every disk that is connected."), ("/private", "Work space of macOS."), ("/bin", "Basic commands of macOS."), ("/sbin", "Basic commands of macOS."),
            ("/usr", "Commands and parts of macOS."), ("/etc", "Settings of macOS."), ("/var", "Work space of macOS."), ("/tmp", "Work space that macOS empties by itself."),
            ("/cores", "Reports of crashes."), ("/dev", "Your hardware, seen as files."), ("/opt", "Extra tools."),
            ("~/Library", "Everything your apps remember. Look inside, but leave the folder itself."),
            ("~/Library/Containers", "Closed rooms of apps, each with its own files."),
            ("~/Library/Group Containers", "Rooms that apps of one maker share."),
            ("~/Library/Accounts", "The accounts you are logged in to."),
            ("~/Library/Application Scripts", "Scripts that apps are allowed to run."),
            ("~/Library/Assistants", "Parts of Siri."), ("~/Library/Assistant", "Parts of Siri."), ("~/Library/Biome", "What macOS learned about how you use your Mac."),
            ("~/Library/Metadata", "What Spotlight and others know about files."), ("~/Library/Suggestions", "What Siri suggests."),
            ("~/Library/Developer", "Files of Xcode."), ("~/Library/Trial", "Tests that Apple runs."), ("~/Library/Daemon Containers", "Rooms of hidden helpers."),
            ("~/Library/IdentityServices", "Your login for iMessage and FaceTime."), ("~/Library/Cookies", "Cookies of apps."), ("~/Library/Sounds", "Alert sounds you added."),
            ("~/.CFUserTextEncoding", "Which language your Mac uses for text."),
        ])
        put(.claude, [
            ("~/.claude", "Everything Claude Code remembers on this Mac."),
            ("~/.claude/CLAUDE.md", "Your standing instructions for Claude, for every chat."),
            ("~/.claude/settings.json", "Your settings of Claude Code."), ("~/.claude/settings.local.json", "Settings of Claude Code for only this Mac."),
            ("~/.claude/keybindings.json", "Your own shortcuts in Claude Code."),
            ("~/.claude/projects", "All your chats, and what Claude remembers for each project."),
            ("~/.claude/skills", "Skills: things Claude learned to do for you."), ("~/.claude/commands", "Your own slash commands."),
            ("~/.claude/agents", "Helpers you made for Claude."), ("~/.claude/mods", "Changes to how Claude Code looks and works."), ("~/.claude/dev-mods", "Mods that are being made."),
            ("~/.claude/plugins", "Plugins you added."), ("~/.claude/hooks", "Small scripts that run around Claude's work."), ("~/.claude/output-styles", "How Claude writes to you."),
            ("~/.claude/plans", "Plans that Claude wrote."), ("~/.claude/todos", "Task lists of your chats."), ("~/.claude/tasks", "Task lists of your chats."),
            ("~/.claude/file-history", "Older versions of files that Claude changed. This is how rewind works."),
            ("~/.claude/history.jsonl", "Everything you typed to Claude Code."), ("~/.claude/uploads", "Files you gave to Claude."),
            ("~/.claude/downloads", "Files that Claude downloaded."), ("~/.claude/backups", "Copies of Claude's settings."), ("~/.claude/sessions", "Which chats are running."),
            ("~/.claude/remote", "Parts for using Claude Code from another computer."), ("~/.claude/ide", "The link with your code editor."),
            ("~/.claude/.credentials.json", "Your login. Keep it to yourself, and just log in again on a new Mac."),
            ("~/.claude.json", "Settings, projects and connected tools of Claude Code. It can hold keys."),
            ("~/Library/Application Support/Claude", "Everything the Claude app remembers."),
            ("~/Library/Application Support/Claude/claude_desktop_config.json", "The tools you connected to the Claude app. It can hold keys."),
            ("~/Library/Application Support/Claude/Claude Extensions", "Extensions you added to the Claude app."),
            ("~/Library/Application Support/Claude/claude-code-sessions", "Chats of the Code tab in the Claude app."),
            ("~/Library/Application Support/Claude/claude-code", "Claude Code itself, inside the Claude app."),
            ("~/Library/Preferences/com.anthropic.claudefordesktop.plist", "Settings of the Claude app."),
            ("~/.local/share/claude", "The versions of Claude Code."), ("~/.local/bin/claude", "The command that starts Claude Code."), ("~/.local/state/claude", "Small notes of Claude Code."),
            ("/Applications/Claude.app", "The Claude app."),
            ("~/Library/Application Support/Gimbal", "Your Gimbal settings."),
        ])
        put(.remake, [
            ("~/.claude/cache", "Copies that Claude Code keeps to be faster."), ("~/.claude/shell-snapshots", "Copies of your Terminal settings, one for each chat."),
            ("~/.claude/statsig", "Which new features are on."), ("~/.claude/telemetry", "Numbers about how Claude Code runs."), ("~/.claude/debug", "Diaries for when something breaks."),
            ("~/.claude/paste-cache", "What you pasted before."), ("~/.claude/session-env", "Work space of running chats."),
            ("~/Library/Logs/Claude", "Diaries of the Claude app."), ("~/Library/Caches/com.anthropic.claudefordesktop", "Copies that the Claude app keeps to be faster."),
            ("~/Library/Caches/com.anthropic.claudefordesktop.ShipIt", "An update of the Claude app that is already done."), ("~/Library/Caches/claude-cli-nodejs", "Diaries of Claude Code."),
        ])
        return all
    }()

    /// Folders that hold the files of apps, one folder or file for each app.
    private static let rooms: [String: (String, String, Verdict)] = [
        "~/Library/Caches": ("Copies that %@ keeps to be faster.", "Copies of an app that is not here now.", .remake),
        "~/Library/Logs": ("A diary of %@.", "A diary of an app.", .remake),
        "~/Library/Saved Application State": ("Which windows of %@ were open.", "Windows of an app that is not here now.", .remake),
        "~/Library/HTTPStorages": ("What websites left in %@.", "What websites left in an app.", .remake),
        "~/Library/WebKit": ("Website data of %@.", "Website data of an app.", .remake),
        "~/Library/Preferences": ("Settings of %@.", "Settings of an app that is not here now.", .yours),
        "~/Library/Application Support": ("What %@ remembers.", "What an app remembers.", .yours),
        "~/Library/Containers": ("The files of %@.", "Files of an app that is not here now.", .yours),
        "~/Library/Group Containers": ("Files that %@ shares.", "Files that apps share.", .yours),
        "~/Library/Application Scripts": ("Scripts of %@.", "Scripts of an app.", .system),
        "~/Library/LaunchAgents": ("Starts a helper of %@ when you log in.", "Starts a small helper when you log in.", .yours),
    ]

    /// In these, every row is worth its own line in a list, and the folder itself is not.
    static let shelves: Set<String> = [
        "~/Library/Caches", "~/Library/Logs", "~/Library/Saved Application State", "~/Library/HTTPStorages", "~/Library/WebKit", "~/.cache",
    ]

    // MARK: Names and kinds

    /// Files and folders that mean the same everywhere.
    private static let names: [String: Purpose] = [
        ".DS_Store": Purpose("How the Finder shows this folder.", .remake),
        ".localized": Purpose("Shows this folder's name in your language.", .system),
        "node_modules": Purpose("Building blocks of a project. They come back with npm install.", .remake),
        "DerivedData": Purpose("What Xcode built. It builds it again.", .remake),
        ".build": Purpose("What Swift built. It builds it again.", .remake),
        "__pycache__": Purpose("Python made this to start faster.", .remake),
        ".venv": Purpose("Python with the parts a project needs. You can make it again.", .remake),
        "Pods": Purpose("Building blocks of an app. They come back with pod install.", .remake),
        ".next": Purpose("What a website project built. It builds it again.", .remake),
        ".git": Purpose("The whole history of this project. Without it, older versions are gone.", .important),
        ".gitignore": Purpose("What git leaves out of this project.", .yours),
        ".env": Purpose("Keys and settings of a project. Keep it to yourself.", .important),
        ".claude": Purpose("Claude's settings, skills and commands for this project.", .claude),
        "CLAUDE.md": Purpose("What Claude has to know about this project.", .claude),
        "CLAUDE.local.md": Purpose("What Claude has to know, only on this Mac.", .claude),
        ".mcp.json": Purpose("The tools Claude may use in this project. It can hold keys.", .claude),
        "README.md": Purpose("Explains this project.", .yours),
        "package.json": Purpose("Name, parts and commands of a JavaScript project.", .yours),
        "Makefile": Purpose("Knows how to build this project.", .yours),
        "Photos Library.photoslibrary": Purpose("Every photo and video in Photos.", .important),
        "Icon\r": Purpose("The picture of this folder.", .yours),
    ]

    private static let kinds: [String: (String, Verdict?)] = {
        var all: [String: (String, Verdict?)] = [:]
        func put(_ words: String, _ line: String, _ verdict: Verdict? = nil) { for word in words.split(separator: " ") { all[String(word)] = (line, verdict) } }
        put("jpg jpeg heic heif png gif webp tiff tif bmp avif", "A picture.")
        put("raw dng cr2 cr3 nef arw", "A photo straight from a camera, with every detail.")
        put("svg", "A drawing that stays sharp at every size.")
        put("psd ai sketch fig xd afdesign afphoto procreate", "A design you can still change.")
        put("mp4 mov m4v avi mkv webm", "A video.")
        put("mp3 m4a wav aiff flac aac ogg", "Sound or music.")
        put("band logicx", "A music project.")
        put("fcpbundle imovielibrary imovieproj prproj aep drp", "A video project you can still change.")
        put("pdf", "A document to read or print.")
        put("doc docx pages odt rtf", "A written document.")
        put("xls xlsx numbers ods", "A spreadsheet.")
        put("csv tsv", "A table as plain text.")
        put("ppt pptx key odp", "A presentation.")
        put("txt md markdown", "Plain text.")
        put("epub mobi", "A book.")
        put("zip rar 7z tar gz tgz bz2 xz", "Files packed together.")
        put("dmg", "A disk image. Mostly an installer you only need once.", .leftover)
        put("pkg mpkg", "An installer. You only need it once.", .leftover)
        put("exe msi", "A Windows installer. It does nothing on a Mac.", .leftover)
        put("iso img", "A copy of a whole disk.")
        put("crdownload download part partial", "A download that never finished.", .leftover)
        put("app", "An app.", .app)
        put("stl 3mf obj step stp f3d scad gcode blend fbx usdz glb gltf", "A 3D model or print.")
        put("swift m h c cpp cc hpp js jsx ts tsx py rb go rs java kt cs php lua r pl sh zsh bash command", "Code or a script.")
        put("html htm css scss", "A web page or how it looks.")
        put("json yaml yml toml xml ini conf cfg", "Settings or data for a program.")
        put("ipynb", "A notebook with Python.")
        put("plist", "Settings of an app.")
        put("sqlite sqlite3 db", "A database of an app.")
        put("sqlite-wal sqlite-shm db-wal db-shm", "The newest part of a database. It belongs to the file next to it.")
        put("log", "A diary of a program.", .remake)
        put("tmp temp", "A work file that something left behind.", .leftover)
        put("bak old orig", "An older copy of a file.")
        put("ttf otf woff woff2 ttc", "A font.")
        put("icns ico", "An app's picture.")
        put("jsonl", "A list of data, one on every line.")
        put("ics", "A calendar or an event.")
        put("vcf", "A contact.")
        put("webloc url", "A link to a website.")
        put("torrent", "Says where to download something.", .leftover)
        put("ipsw", "The system of an iPhone or a Mac. Apple gives it to you again.", .remake)
        put("photoslibrary", "Every photo and video in Photos.", .important)
        put("pem p12 pfx keychain-db kdbx", "Keys or passwords. Keep it to yourself.", .important)
        put("dylib so framework bundle kext", "A part of a program.")
        put("ovpn mobileconfig", "Settings for a network or a Mac.")
        put("savedstate", "Which windows were open.", .remake)
        put("cargo", "A pack of Gimbal Cargo.", .important)
        return all
    }()

    // MARK: Questions

    func short(_ full: String) -> String {
        // macOS has a second name for a few folders: /var is also /private/var.
        let path = full.hasPrefix("/private/") && !home.hasPrefix("/private/") ? String(full.dropFirst(8)) : full
        return path == home ? "~" : (path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path)
    }

    func about(_ path: String, isFolder: Bool) -> Purpose {
        let place = short(path)
        if let own = Atlas.places[place] { return own }
        let parent = (place as NSString).deletingLastPathComponent, name = (place as NSString).lastPathComponent
        // A chat has a meaning of its own.
        if place.hasPrefix("~/.claude/projects/") {
            if name == "memory" { return Purpose("What Claude remembers about this project.", .claude) }
            if parent.hasSuffix("/memory") { return Purpose("One thing Claude remembers.", .claude) }
            if name.hasSuffix(".jsonl") { return Purpose("One chat, with everything Claude did in it.", .claude) }
            if parent == "~/.claude/projects" { return Purpose("The chats in \(Atlas.folder(name)).", .claude) }
        }
        if parent == "~/.claude/skills" { return Purpose("A skill Claude can use.", .claude) }
        if parent == "~/.claude/mods" { return Purpose("A change to how Claude Code looks or works.", .claude) }
        if place.hasPrefix("~/Library/Caches/com.anthropic.") { return Purpose("Copies that Claude keeps to be faster.", .remake) }
        if let known = Atlas.names[name] { return known }
        if name.hasPrefix(".env.") { return Atlas.names[".env"]! }
        if name.hasPrefix("._") { return Purpose("Extra data of the file with the same name, from another disk.", .remake) }
        if let room = Atlas.rooms[parent] { return inside(room, name) }

        let kind = Atlas.kinds[(name as NSString).pathExtension.lowercased()]
        let around = verdict(of: parent)
        // A log in a cache is still a cache, and nothing below macOS becomes yours.
        if let kind = kind, !isFolder || kind.1 == .app || kind.1 == .important || (name as NSString).pathExtension.count > 3 {
            let verdict = kind.1.flatMap { around == .yours || around == .app || $0 == .important ? $0 : nil } ?? (around == .app && place.hasSuffix(".app") ? .app : around)
            return Purpose(kind.0, verdict)
        }
        if isFolder { return Purpose(Atlas.folderLine(around, within: topic(of: parent)), around) }
        return Purpose(around == .system ? "A part of macOS." : (around == .remake ? "A copy or work file." : "A file without a known kind."), around)
    }

    /// The verdict of the nearest folder that Gimbal knows.
    func verdict(of place: String) -> Verdict {
        var at = place
        while true {
            if let own = Atlas.places[at] { return at == "~/Library/Containers" || at == "~/Library/Group Containers" ? .yours : own.verdict }
            let name = (at as NSString).lastPathComponent
            if let known = Atlas.names[name] { return known.verdict }
            if name.hasSuffix(".app") { return .app }
            let up = (at as NSString).deletingLastPathComponent
            if up == at || up.isEmpty { return .system }
            if let room = Atlas.rooms[up] { return inside(room, name).verdict }
            at = up
        }
    }

    private func topic(of place: String) -> String? {
        var at = place
        while !Atlas.places.keys.contains(at) {
            let up = (at as NSString).deletingLastPathComponent
            if up == at || up.isEmpty { return nil }
            if Atlas.rooms[up] != nil { return nameOf((at as NSString).lastPathComponent) }
            at = up
        }
        return nil
    }

    private func inside(_ room: (String, String, Verdict), _ name: String) -> Purpose {
        if name.hasPrefix("com.apple.") || name.hasPrefix("group.com.apple.") || name.hasPrefix("systemgroup.") {
            // Apple's caches come back too, but its settings and rooms are better left alone.
            return Purpose(String(format: room.0, nameOf(name) ?? "macOS"), room.2 == .remake ? .remake : .system)
        }
        guard let app = nameOf(name) else { return Purpose(room.1, room.2) }
        return Purpose(String(format: room.0, app), app == "Claude" && room.2 == .yours ? .claude : room.2)
    }

    /// "com.spotify.client.plist" is Spotify. A name without dots is mostly the app's own name.
    private func nameOf(_ name: String) -> String? {
        var id = name
        for end in [".plist", ".savedState", ".binarycookies"] where id.hasSuffix(end) { id = String(id.dropLast(end.count)) }
        if !id.contains(".") { return id }
        if let app = appName(id) { return app }
        // Helpers have a longer ID than their app, and shared rooms have a team or "group" in front.
        var parts = id.split(separator: ".").map(String.init)
        if let first = parts.first, first == "group" || (first.count == 10 && first == first.uppercased()) { parts.removeFirst() }
        while parts.count >= 3 {
            if let app = appName(parts.joined(separator: ".")) { return app }
            parts.removeLast()
        }
        return nil
    }

    private static func folderLine(_ verdict: Verdict, within app: String?) -> String {
        if let app = app { return "A folder of \(app)." }
        switch verdict {
        case .system: return "A folder of macOS."
        case .remake: return "Copies and work files."
        case .claude: return "A folder of Claude."
        case .app: return "A folder of an app."
        default: return "A folder of yours."
        }
    }

    /// "-Users-sam-Projects-rocket" is how Claude writes a folder in the name of its chats.
    static func folder(_ name: String) -> String {
        let parts = name.split(separator: "-").map(String.init)
        guard parts.count > 2, parts[0] == "Users" || parts[0] == "home" else { return parts.count == 2 && (parts[0] == "Users" || parts[0] == "home") ? "your home folder" : name }
        return parts.dropFirst(2).joined(separator: " ")
    }

    // MARK: What may go

    private static let fixed: Set<String> = [
        "~", "~/Desktop", "~/Documents", "~/Downloads", "~/Pictures", "~/Music", "~/Movies", "~/Public", "~/Library", "~/Applications", "~/.Trash", "~/.ssh", "~/.gnupg", "~/.config", "~/.local",
        "~/.claude", "~/.claude/projects", "~/Library/Mobile Documents", "~/Library/Mobile Documents/com~apple~CloudDocs",
    ]
    private static let closed = ["~/Library/Keychains", "~/Library/Accounts", "~/Library/IdentityServices", "~/Library/Application Support/Gimbal/signing", "~/.Trash"]
    private static let apples: Set<String> = ["Safari", "Utilities"]

    /// Why this must stay, or nil when it may go to the Trash.
    func mustStay(_ path: String) -> String? {
        let clean = (path as NSString).standardizingPath
        let place = short(clean)
        if place.hasPrefix("/Applications/") {
            let rest = place.dropFirst("/Applications/".count)
            if !rest.contains("/"), rest.hasSuffix(".app"), !Atlas.apples.contains(String(rest.dropLast(4))) { return nil }
            return "This belongs to an app or to macOS."
        }
        guard place.hasPrefix("~/") else { return place.hasPrefix("/Volumes/") && place.split(separator: "/").count > 2 ? nil : "This is part of macOS." }
        if Atlas.fixed.contains(place) { return "Your Mac needs this folder. You can clean up inside it." }
        // The folders right inside Library hold every app together.
        if place.hasPrefix("~/Library/") && place.split(separator: "/").count == 3 { return "This folder holds the files of many apps. Look inside it." }
        for shut in Atlas.closed where place == shut || place.hasPrefix(shut + "/") { return "Your passwords, keys or accounts are in here." }
        if about(clean, isFolder: true).verdict == .system { return "Your Mac needs this." }
        return nil
    }
}
