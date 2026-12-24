import Foundation

/// The apps inside Gimbal. Each one has its own main switch, and costs nothing while it is off.
enum Part: String, Codable, CaseIterable, Identifiable {
    case trackpad, dock, island, widgets, menuBar, windows, clipboard, wallpapers, files, cargo, colors

    var id: String { rawValue }

    private var info: (String, String, String) {
        switch self {
        case .trackpad: return ("Trackpad", "hand.point.up.left.fill", "Hold one key and the edges and the middle of your trackpad do what you choose.")
        case .dock: return ("Dock", "dock.rectangle", "A glass Dock with your apps and live widgets beside them.")
        case .island: return ("Notch", "capsule.tophalf.filled", "A glass pill at the top of the screen. Rest the pointer on it and it opens.")
        case .widgets: return ("Desktop Widgets", "square.grid.2x2.fill", "Live glass cards on your desktop, wherever you put them.")
        case .menuBar: return ("Menu Bar", "menubar.rectangle", "Small live figures in the menu bar. Click one for its card.")
        case .windows: return ("Windows", "rectangle.split.2x1.fill", "Glide windows into place with a shortcut or by dragging them to an edge.")
        case .clipboard: return ("Clipboard", "doc.on.clipboard.fill", "Everything you copied, searchable and one shortcut away.")
        case .wallpapers: return ("Wallpapers", "photo.fill", "720 wallpapers that Gimbal draws itself, sharp on every display.")
        case .files: return ("Files", "folder.fill", "A fast file browser with two panes, real folder sizes and a command list.")
        case .cargo: return ("Cargo", "shippingbox.fill", "Says what every file is for, cleans up fast, and packs Claude's things and yours for a new Mac.")
        case .colors: return ("Color Scan", "camera.filters", "Hold something up to the camera. Its color flows over your whole screen, and its code is copied.")
        }
    }

    var title: String { info.0 }
    var symbol: String { info.1 }
    var line: String { info.2 }
}

// MARK: - Widgets

enum GadgetGroup: String, CaseIterable, Identifiable {
    case time = "Time And Calendar"
    case focus = "Focus"
    case media = "Music And Photos"
    case mac = "Your Mac"
    case tools = "Tools"
    case developer = "Developer"
    var id: String { rawValue }
}

/// One live widget. The Dock, the notch, the menu bar and the desktop all draw from this list.
enum Gadget: String, Codable, CaseIterable, Identifiable {
    case clock, digital, flip, words, worldClock, calendar, upNext, countdown, progress, yearDots, moon, daylight, weekend
    case timer, pomodoro, stopwatch, todo, note, counter, breathe
    case music, photos, mirror
    case battery, devices, sound, keepAwake, activity, network, storage, health, wifi, heat, lock, appearance, launcher
    case calculator, colors, shelf, clips, qr, converter, generator, dictionary
    case servers, git, containers, ping, stamp, claude

    var id: String { rawValue }

    private var info: (String, String, GadgetGroup, String) {
        switch self {
        case .clock: return ("Clock", "clock.fill", .time, "The time on a dial.")
        case .digital: return ("Digital Clock", "textformat.123", .time, "The time in dots, with the date.")
        case .flip: return ("Flip Clock", "rectangle.split.1x2.fill", .time, "Cards that turn over each minute.")
        case .words: return ("Word Clock", "text.quote", .time, "The time, written out.")
        case .worldClock: return ("World Clocks", "globe.europe.africa.fill", .time, "The time in cities you choose.")
        case .calendar: return ("Month", "calendar", .time, "This month at a glance.")
        case .upNext: return ("Up Next", "calendar.badge.clock", .time, "Your next events. Asks for your calendar.")
        case .countdown: return ("Countdown", "flag.checkered", .time, "Days until the dates that matter.")
        case .progress: return ("Progress", "chart.bar.fill", .time, "How far through the day, week, month and year it is.")
        case .yearDots: return ("Year In Dots", "circle.grid.3x3.fill", .time, "One dot for every day of the year.")
        case .moon: return ("Moon", "moon.stars.fill", .time, "Tonight's moon and the next full one.")
        case .daylight: return ("Daylight", "sun.horizon.fill", .time, "Sunrise, sunset and the length of the day.")
        case .weekend: return ("Weekend", "party.popper.fill", .time, "How long until the weekend.")
        case .timer: return ("Timer", "timer", .focus, "Count down. Scroll on it to set it.")
        case .pomodoro: return ("Focus Rounds", "brain.head.profile", .focus, "25 minutes of work, 5 minutes of rest.")
        case .stopwatch: return ("Stopwatch", "stopwatch.fill", .focus, "With laps.")
        case .todo: return ("To-Do", "checklist", .focus, "A short list you tick off.")
        case .note: return ("Note", "note.text", .focus, "One quick note.")
        case .counter: return ("Counter", "plus.forwardslash.minus", .focus, "Click to count up.")
        case .breathe: return ("Breathe", "wind", .focus, "Four seconds in, four seconds out.")
        case .music: return ("Now Playing", "music.note", .media, "Music and Spotify, with controls.")
        case .photos: return ("Photo Frame", "photo.on.rectangle", .media, "Pictures from a folder you choose.")
        case .mirror: return ("Mirror", "person.crop.square.fill", .media, "Your camera, only while it is open.")
        case .battery: return ("Battery", "battery.75", .mac, "Charge and time left.")
        case .devices: return ("Devices", "headphones", .mac, "The battery of your mouse, keyboard and headphones.")
        case .sound: return ("Sound", "speaker.wave.2.fill", .mac, "Scroll on it for volume.")
        case .keepAwake: return ("Keep Awake", "cup.and.saucer.fill", .mac, "Your Mac stays awake as long as you say.")
        case .activity: return ("Activity", "cpu.fill", .mac, "Processor and memory.")
        case .network: return ("Network", "arrow.up.arrow.down", .mac, "Download and upload speed.")
        case .storage: return ("Storage", "internaldrive.fill", .mac, "Free space on your Mac.")
        case .health: return ("Mac Health", "heart.fill", .mac, "Uptime, heat and memory pressure.")
        case .wifi: return ("Wi-Fi Signal", "wifi", .mac, "How strong your Wi-Fi is.")
        case .heat: return ("Heat And Fans", "thermometer.medium", .mac, "Temperature and fan speed.")
        case .lock: return ("Lock And Sleep", "lock.fill", .mac, "One click locks your Mac.")
        case .appearance: return ("Light Or Dark", "circle.lefthalf.filled", .mac, "One click changes the look of your Mac.")
        case .launcher: return ("Favorites", "star.fill", .mac, "Four apps you open a lot.")
        case .calculator: return ("Calculator", "equal.square.fill", .tools, "Type a sum.")
        case .colors: return ("Color Picker", "eyedropper", .tools, "Pick any color on your screen.")
        case .shelf: return ("Shelf", "tray.full.fill", .tools, "Park files here and drag them out later.")
        case .clips: return ("Clipboard", "doc.on.clipboard", .tools, "Your last copies. Needs the Clipboard part.")
        case .qr: return ("QR Code", "qrcode", .tools, "Turns your copied link into a code for your phone.")
        case .converter: return ("Converter", "arrow.left.arrow.right", .tools, "Length, weight, heat and more.")
        case .generator: return ("Generator", "dice.fill", .tools, "Passwords, dice and lucky numbers.")
        case .dictionary: return ("Dictionary", "character.book.closed.fill", .tools, "Look up a word on your Mac.")
        case .servers: return ("Dev Servers", "server.rack", .developer, "What is listening on this Mac.")
        case .git: return ("Git", "arrow.triangle.branch", .developer, "Branch and changes of your projects.")
        case .containers: return ("Containers", "shippingbox.fill", .developer, "Docker containers that run.")
        case .ping: return ("Ping", "dot.radiowaves.left.and.right", .developer, "How fast a server answers.")
        case .stamp: return ("Timestamp", "number", .developer, "Now, the way computers write it.")
        case .claude: return ("AI Usage", "sparkles", .developer, "Your Claude limits, tokens and running chats.")
        }
    }

    var title: String { info.0 }
    var symbol: String { info.1 }
    var group: GadgetGroup { info.2 }
    var line: String { info.3 }

    /// Widgets that make sense as a small figure in the menu bar.
    var inMenuBar: Bool {
        switch self {
        case .flip, .words, .yearDots, .breathe, .photos, .mirror, .launcher, .calculator, .converter, .generator, .dictionary, .stamp, .qr:
            return false
        default: return true
        }
    }
}

enum GadgetSize: String, Codable, CaseIterable, Identifiable {
    case small, medium, large
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    var width: Double { self == .small ? 164 : 344 }
    var height: Double { self == .large ? 344 : 164 }
}

/// The choices that belong to a widget itself, the same wherever it is shown.
struct GadgetChoices: Codable, Equatable {
    var city = "Amsterdam"
    var latitude = 52.37
    var longitude = 4.90
    var clocks = ["America/Los_Angeles", "America/Chicago", "Asia/Tokyo"]
    var countdowns = [DateMark(name: "New Year", day: "2027-01-01", id: "first")]
    var photoFolder = ""
    var gitFolders: [String] = []
    var pingHost = "1.1.1.1"
    var timerMinutes = 10
    var focusMinutes = 25
    var restMinutes = 5
    var favorites = ["com.apple.Safari", "com.apple.mail", "com.apple.Notes", "com.apple.systempreferences"]
    var artwork = false
    /// How far the round arrows on the music card jump.
    var skipSeconds = 10
    /// user@computer when your Claude Code chats run somewhere else. Empty means this Mac.
    var aiHost = ""
    var twentyFourHours = true
}

struct DateMark: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    /// Year-month-day, so a time zone never moves it.
    var day: String

    init(name: String, day: String, id: String = UUID().uuidString) {
        self.id = id
        self.name = name
        self.day = day
    }
}

// MARK: - Glass

enum GlassKind: String, Codable, CaseIterable, Identifiable {
    case clear, frosted, deep
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

struct GlassLook: Codable, Equatable {
    var kind: GlassKind = .frosted
    /// How much of the theme color shines through.
    var tint: Double = 0.3
    var rim = true
    /// The light on the edge follows the pointer.
    var liveLight = true
    var dots = true
    var round: Double = 1
}

// MARK: - Dock

enum DockHover: String, Codable, CaseIterable, Identifiable {
    case still, rise, grow
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

enum DockHiding: String, Codable, CaseIterable, Identifiable {
    case never, smart, always
    var id: String { rawValue }
    var title: String {
        switch self {
        case .never: return "Always There"
        case .smart: return "When In The Way"
        case .always: return "Until You Point"
        }
    }
}

enum DockAlign: String, Codable, CaseIterable, Identifiable {
    case left, center, right
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

struct DockSettings: Codable, Equatable {
    var on = false
    var hideApple = true
    var size: Double = 50
    var hover: DockHover = .grow
    var hiding: DockHiding = .smart
    var align: DockAlign = .center
    var pieces = true
    var openDots = true
    var openApps = true
    var names = true
    var trash = true
    var downloads = true
    var scrollGadgets = true
    /// Bundle identifiers. Empty means: the apps in Apple's Dock.
    var apps: [String] = []
    var gadgets: [Gadget] = [.music, .timer, .battery, .clock]
}

// MARK: - Notch

struct IslandSettings: Codable, Equatable {
    var on = false
    /// Off means it opens with a click.
    var hover = true
    var live = true
    var volumeSign = true
    var lightSign = true
    var capsSign = true
    var powerSign = true
    var netSign = true
    var micSign = true
    var width: Double = 190
    var tabs: [Gadget] = [.music, .timer, .upNext, .battery, .shelf, .note, .todo, .activity, .keepAwake, .colors]
}

// MARK: - Desktop widgets

struct PlacedGadget: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var gadget: Gadget
    var size: GadgetSize = .small
    /// Points from the top left corner of the main screen.
    var x: Double
    var y: Double

    init(_ gadget: Gadget, _ size: GadgetSize, x: Double, y: Double, id: String = UUID().uuidString) {
        self.id = id
        self.gadget = gadget
        self.size = size
        self.x = x
        self.y = y
    }
}

struct WidgetSettings: Codable, Equatable {
    var on = false
    var locked = false
    var snap = true
    var everySpace = true
    var items: [PlacedGadget] = [
        PlacedGadget(.digital, .medium, x: 28, y: 52, id: "first-1"),
        PlacedGadget(.activity, .small, x: 28, y: 232, id: "first-2"),
        PlacedGadget(.battery, .small, x: 208, y: 232, id: "first-3"),
        PlacedGadget(.calendar, .small, x: 28, y: 412, id: "first-4"),
        PlacedGadget(.moon, .small, x: 208, y: 412, id: "first-5"),
    ]
}

extension WidgetSettings {
    /// Where a widget ends up when you let go of it: on the grid and never off the screen.
    /// The grid fits two small widgets next to each other under a wide one.
    static func settled(_ x: Double, _ y: Double, _ size: GadgetSize, snap: Bool, width: Double, height: Double, bar: Double) -> (x: Double, y: Double) {
        let left = snap ? ((x - 28) / 20).rounded() * 20 + 28 : x, top = snap ? ((y - 52) / 20).rounded() * 20 + 52 : y
        return (min(max(8, left), max(8, width - size.width - 8)), min(max(bar + 8, top), max(bar + 8, height - size.height - 8)))
    }

    /// The first place where a new widget does not cover another one. Counts from the top left, column by column.
    func freeSpot(_ size: GadgetSize, width: Double, height: Double) -> (x: Double, y: Double) {
        var x = 28.0
        while x + size.width <= width - 8 {
            var y = 52.0
            while y + size.height <= height - 90 {
                let taken = items.contains { item in
                    x < item.x + item.size.width + 12 && item.x < x + size.width + 12
                        && y < item.y + item.size.height + 12 && item.y < y + size.height + 12
                }
                if !taken { return (x, y) }
                y += 20
            }
            x += 20
        }
        return (60, 90)
    }
}

// MARK: - Menu bar

enum MenuStyle: String, Codable, CaseIterable, Identifiable {
    case figure, graph, both
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

struct MenuBarSettings: Codable, Equatable {
    var on = false
    var style: MenuStyle = .both
    var symbols = true
    var items: [Gadget] = [.activity, .network, .timer]
}

// MARK: - Windows

struct WindowSettings: Codable, Equatable {
    var on = false
    var keys = true
    var drag = true
    var preview = true
    var glide = true
    var cycle = true
    var anywhere = true
    var grid = true
    var strip = true
    var desks = true
    var gap: Double = 8
    /// Keyboard shortcuts that differ from the standard ones, by the name of the place.
    var shortcuts: [String: String] = [:]

    func shortcut(_ place: WindowPlace) -> String {
        shortcuts[place.rawValue] ?? place.standardKey
    }
}

/// Every place a window can go. x, y, width and height are parts of the free screen, from the top left.
enum WindowPlace: String, Codable, CaseIterable, Identifiable {
    case left, right, top, bottom
    case topLeft, topRight, bottomLeft, bottomRight
    case firstThird, middleThird, lastThird, firstTwoThirds, middleTwoThirds, lastTwoThirds
    case firstFourth, secondFourth, thirdFourth, lastFourth, firstThreeFourths, lastThreeFourths
    case sixthTopLeft, sixthTopMiddle, sixthTopRight, sixthBottomLeft, sixthBottomMiddle, sixthBottomRight
    case fill, almost, tall, wide, center, reading
    case larger, smaller, restore, nextDisplay, previousDisplay

    var id: String { rawValue }

    private var info: (String, String, (Double, Double, Double, Double)?) {
        let t = 1.0 / 3
        switch self {
        case .left: return ("Left Half", "ctrl+alt+left", (0, 0, 0.5, 1))
        case .right: return ("Right Half", "ctrl+alt+right", (0.5, 0, 0.5, 1))
        case .top: return ("Top Half", "ctrl+alt+up", (0, 0, 1, 0.5))
        case .bottom: return ("Bottom Half", "ctrl+alt+down", (0, 0.5, 1, 0.5))
        case .topLeft: return ("Top Left", "ctrl+alt+u", (0, 0, 0.5, 0.5))
        case .topRight: return ("Top Right", "ctrl+alt+i", (0.5, 0, 0.5, 0.5))
        case .bottomLeft: return ("Bottom Left", "ctrl+alt+j", (0, 0.5, 0.5, 0.5))
        case .bottomRight: return ("Bottom Right", "ctrl+alt+k", (0.5, 0.5, 0.5, 0.5))
        case .firstThird: return ("First Third", "ctrl+alt+d", (0, 0, t, 1))
        case .middleThird: return ("Middle Third", "ctrl+alt+f", (t, 0, t, 1))
        case .lastThird: return ("Last Third", "ctrl+alt+g", (2 * t, 0, t, 1))
        case .firstTwoThirds: return ("First Two Thirds", "ctrl+alt+e", (0, 0, 2 * t, 1))
        case .middleTwoThirds: return ("Middle Two Thirds", "ctrl+alt+r", (t / 2, 0, 2 * t, 1))
        case .lastTwoThirds: return ("Last Two Thirds", "ctrl+alt+t", (t, 0, 2 * t, 1))
        case .firstFourth: return ("First Fourth", "", (0, 0, 0.25, 1))
        case .secondFourth: return ("Second Fourth", "", (0.25, 0, 0.25, 1))
        case .thirdFourth: return ("Third Fourth", "", (0.5, 0, 0.25, 1))
        case .lastFourth: return ("Last Fourth", "", (0.75, 0, 0.25, 1))
        case .firstThreeFourths: return ("First Three Fourths", "", (0, 0, 0.75, 1))
        case .lastThreeFourths: return ("Last Three Fourths", "", (0.25, 0, 0.75, 1))
        case .sixthTopLeft: return ("Sixth, Top Left", "", (0, 0, t, 0.5))
        case .sixthTopMiddle: return ("Sixth, Top Middle", "", (t, 0, t, 0.5))
        case .sixthTopRight: return ("Sixth, Top Right", "", (2 * t, 0, t, 0.5))
        case .sixthBottomLeft: return ("Sixth, Bottom Left", "", (0, 0.5, t, 0.5))
        case .sixthBottomMiddle: return ("Sixth, Bottom Middle", "", (t, 0.5, t, 0.5))
        case .sixthBottomRight: return ("Sixth, Bottom Right", "", (2 * t, 0.5, t, 0.5))
        case .fill: return ("Fill Screen", "ctrl+alt+return", (0, 0, 1, 1))
        case .almost: return ("Almost Full", "", (0.05, 0.05, 0.9, 0.9))
        case .tall: return ("Full Height", "ctrl+alt+shift+up", nil)
        case .wide: return ("Full Width", "ctrl+alt+shift+right", nil)
        case .center: return ("Center", "ctrl+alt+c", nil)
        case .reading: return ("Reading Column", "ctrl+alt+v", (0.25, 0, 0.5, 1))
        case .larger: return ("Larger", "ctrl+alt+=", nil)
        case .smaller: return ("Smaller", "ctrl+alt+-", nil)
        case .restore: return ("Put Back", "ctrl+alt+delete", nil)
        case .nextDisplay: return ("Next Display", "ctrl+alt+cmd+right", nil)
        case .previousDisplay: return ("Previous Display", "ctrl+alt+cmd+left", nil)
        }
    }

    var title: String { info.0 }
    var standardKey: String { info.1 }
    var unit: (x: Double, y: Double, w: Double, h: Double)? {
        info.2.map { (x: $0.0, y: $0.1, w: $0.2, h: $0.3) }
    }

    /// Where a half or a corner goes when you press the same shortcut again.
    var cycle: [WindowPlace] {
        switch self {
        case .left: return [.left, .firstTwoThirds, .firstThird]
        case .right: return [.right, .lastTwoThirds, .lastThird]
        case .topLeft: return [.topLeft, .sixthTopLeft]
        case .topRight: return [.topRight, .sixthTopRight]
        case .bottomLeft: return [.bottomLeft, .sixthBottomLeft]
        case .bottomRight: return [.bottomRight, .sixthBottomRight]
        case .firstThird: return [.firstThird, .firstFourth]
        case .lastThird: return [.lastThird, .lastFourth]
        case .fill: return [.fill, .almost]
        default: return [self]
        }
    }
}

// MARK: - Clipboard

struct ClipboardSettings: Codable, Equatable {
    var on = false
    var shortcut = "shift+cmd+v"
    /// Tapping the left Command key twice opens it too.
    var doubleTap = false
    var pictures = true
    var skipPasswords = true
    var forgetCodes = true
    var pasteAtOnce = true
    var keep = 500
    /// Days before a copy is forgotten. 0 keeps it.
    var days = 30
    var quietApps = [
        "com.apple.keychainaccess", "com.apple.Passwords", "com.1password.1password", "com.agilebits.onepassword7",
        "com.bitwarden.desktop", "org.keepassxc.keepassxc", "com.dashlane.dashlanephonefinal",
    ]
}

// MARK: - Wallpapers

enum Shuffle: String, Codable, CaseIterable, Identifiable {
    case off, hour, day, wake
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: return "Off"
        case .hour: return "Every Hour"
        case .day: return "Every Day"
        case .wake: return "On Wake"
        }
    }
}

struct WallpaperSettings: Codable, Equatable {
    var on = false
    /// The name of a drawn wallpaper such as "Launch-0-1", or the path of a picture of your own.
    var current = ""
    var shuffle: Shuffle = .off
    var onlyFavorites = false
    var pairs = true
    var everySpace = true
    var favorites: [String] = []
}

// MARK: - Files

struct FileSettings: Codable, Equatable {
    var on = false
    var shortcut = "ctrl+alt+cmd+f"
    var hidden = false
    var sizes = true
    var twoPanes = false
    var gitMarks = true
    var preview = true
}

// MARK: - Cargo

struct CargoSettings: Codable, Equatable {
    var on = false
    var shortcut = "ctrl+alt+cmd+g"
    /// Also an app of its own in Applications.
    var ownApp = true
    var hidden = true
    /// Also asks the computer where your Claude chats run.
    var server = true
    /// Rows a second, while you hold ⌘.
    var speed = 8.0
}

/// Everything that is new next to the trackpad.
struct PartSettings: Codable, Equatable {
    /// The apps you added in the launcher. Each one has its own tab.
    var added: [Part] = [.trackpad]
    var glass = GlassLook()
    var gadgets = GadgetChoices()
    var dock = DockSettings()
    var island = IslandSettings()
    var widgets = WidgetSettings()
    var menuBar = MenuBarSettings()
    var windows = WindowSettings()
    var clipboard = ClipboardSettings()
    var wallpapers = WallpaperSettings()
    var files = FileSettings()
    var cargo = CargoSettings()
    var colors = ScanSettings()
}

extension Config {
    func isOn(_ part: Part) -> Bool {
        switch part {
        case .trackpad: return enabled
        case .dock: return parts.dock.on
        case .island: return parts.island.on
        case .widgets: return parts.widgets.on
        case .menuBar: return parts.menuBar.on
        case .windows: return parts.windows.on
        case .clipboard: return parts.clipboard.on
        case .wallpapers: return parts.wallpapers.on
        case .files: return parts.files.on
        case .cargo: return parts.cargo.on
        case .colors: return parts.colors.on
        }
    }

    mutating func turn(_ part: Part, on: Bool) {
        switch part {
        case .trackpad: enabled = on
        case .dock: parts.dock.on = on
        case .island: parts.island.on = on
        case .widgets: parts.widgets.on = on
        case .menuBar: parts.menuBar.on = on
        case .windows: parts.windows.on = on
        case .clipboard: parts.clipboard.on = on
        case .wallpapers: parts.wallpapers.on = on
        case .files: parts.files.on = on
        case .cargo: parts.cargo.on = on
        case .colors: parts.colors.on = on
        }
    }

    /// Adding an app switches it on. Removing it keeps its settings for next time.
    mutating func add(_ part: Part) {
        if !parts.added.contains(part) { parts.added = Part.allCases.filter { parts.added.contains($0) || $0 == part } }
        turn(part, on: true)
    }

    mutating func remove(_ part: Part) {
        parts.added.removeAll { $0 == part }
        turn(part, on: false)
    }

    /// The second process only runs while one of these is on.
    var needsParts: Bool {
        Part.allCases.contains { $0 != .trackpad && isOn($0) }
    }
}

extension Store {
    /// For the parts that change a setting themselves, such as a widget you dragged. Reads first, so nobody's change is lost.
    static func change(_ edit: (inout Config) -> Void) -> Config {
        var config = load()
        edit(&config)
        save(config)
        return config
    }

    static func shared(_ name: String) -> URL { folder.appendingPathComponent(name) }
}
