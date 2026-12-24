import Foundation

/// Names shared by the background app and the settings app.
enum GB {
    static let agentID = "local.gimbal.agent"
    static let settingsID = "local.gimbal.settings"
    /// Both come from the app's Info.plist, which build.sh fills in.
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? News.newest?.version ?? "0"
    /// The computer that has newer versions. Empty means this copy never looks for updates.
    static let updateHost = Bundle.main.object(forInfoDictionaryKey: "GimbalUpdateHost") as? String ?? ""
    /// The public version gets finished apps from GitHub. A copy you build yourself can use your own server.
    static let fromGitHub = updateHost.hasPrefix("github:")
    static let homePage = fromGitHub ? URL(string: "https://github.com/" + updateHost.dropFirst(7)) : nil
    static let configChanged = Notification.Name("local.gimbal.config-changed")
    static let ping = Notification.Name("local.gimbal.ping")
    static let status = Notification.Name("local.gimbal.status")
    static let test = Notification.Name("local.gimbal.test")
    static let event = Notification.Name("local.gimbal.event")
    static let updateNow = Notification.Name("local.gimbal.update-now")
    static let askPermission = Notification.Name("local.gimbal.ask-permission")
    static let partsID = "local.gimbal.parts"
    static let filesID = "local.gimbal.files"
    static let cargoID = "local.gimbal.cargo"
    static let colorsID = "local.gimbal.colors"
    static let partsStatus = Notification.Name("local.gimbal.parts-status")
}

// MARK: - Actions

enum ActionGroup: String, CaseIterable {
    case basic = "Basic"
    case media = "Music And Sound"
    case screen = "Screen"
    case mac = "Your Mac"
    case editing = "Editing"
    case tabs = "Tabs And Windows"
    case arrange = "Arrange Windows"
    case custom = "Your Own"
}

enum ActionKind: String, Codable, CaseIterable, Identifiable {
    case none
    case playPause, nextTrack, previousTrack, skipBack5, skipBack10, skipAhead5, skipAhead10, mute, volumeUp, volumeDown
    case brightnessUp, brightnessDown, sleepDisplay, lockScreen
    case shotScreen, shotArea, shotTools
    case missionControl, appWindows, showDesktop, spotlight, emoji
    case copy, paste, cut, undo, redo, selectAll, find, save
    case newTab, closeTab, reopenTab, nextTab, previousTab, back, forward, reload
    case minimize, fullScreen, lastApp, hideApp
    case snapLeft, snapRight, snapFill, snapCenter
    case keystroke, open, typeText, shortcut

    var id: String { rawValue }

    private var info: (String, String, ActionGroup) {
        switch self {
        case .none: return ("Nothing", "circle.dashed", .basic)
        case .playPause: return ("Play Or Pause", "playpause.fill", .media)
        case .nextTrack: return ("Next Track", "forward.fill", .media)
        case .previousTrack: return ("Previous Track", "backward.fill", .media)
        case .skipBack5: return ("Back 5 Seconds", "gobackward.5", .media)
        case .skipBack10: return ("Back 10 Seconds", "gobackward.10", .media)
        case .skipAhead5: return ("Forward 5 Seconds", "goforward.5", .media)
        case .skipAhead10: return ("Forward 10 Seconds", "goforward.10", .media)
        case .mute: return ("Mute", "speaker.slash.fill", .media)
        case .volumeUp: return ("Volume Up", "speaker.wave.3.fill", .media)
        case .volumeDown: return ("Volume Down", "speaker.wave.1.fill", .media)
        case .brightnessUp: return ("Brighter", "sun.max.fill", .screen)
        case .brightnessDown: return ("Dimmer", "sun.min.fill", .screen)
        case .sleepDisplay: return ("Sleep Display", "moon.fill", .screen)
        case .lockScreen: return ("Lock Screen", "lock.fill", .screen)
        case .shotScreen: return ("Screenshot", "camera.fill", .screen)
        case .shotArea: return ("Screenshot Area", "camera.viewfinder", .screen)
        case .shotTools: return ("Screenshot Tools", "rectangle.dashed", .screen)
        case .missionControl: return ("Mission Control", "rectangle.3.group", .mac)
        case .appWindows: return ("App Windows", "macwindow.on.rectangle", .mac)
        case .showDesktop: return ("Show Desktop", "menubar.dock.rectangle", .mac)
        case .spotlight: return ("Spotlight", "magnifyingglass", .mac)
        case .emoji: return ("Emoji Picker", "face.smiling", .mac)
        case .copy: return ("Copy", "doc.on.doc", .editing)
        case .paste: return ("Paste", "doc.on.clipboard", .editing)
        case .cut: return ("Cut", "scissors", .editing)
        case .undo: return ("Undo", "arrow.uturn.backward", .editing)
        case .redo: return ("Redo", "arrow.uturn.forward", .editing)
        case .selectAll: return ("Select All", "selection.pin.in.out", .editing)
        case .find: return ("Find", "doc.text.magnifyingglass", .editing)
        case .save: return ("Save", "square.and.arrow.down", .editing)
        case .newTab: return ("New Tab", "plus.square", .tabs)
        case .closeTab: return ("Close Tab", "xmark.square", .tabs)
        case .reopenTab: return ("Reopen Tab", "arrow.uturn.left.square", .tabs)
        case .nextTab: return ("Next Tab", "arrow.right.square", .tabs)
        case .previousTab: return ("Previous Tab", "arrow.left.square", .tabs)
        case .back: return ("Back", "chevron.left", .tabs)
        case .forward: return ("Forward", "chevron.right", .tabs)
        case .reload: return ("Reload", "arrow.clockwise", .tabs)
        case .minimize: return ("Minimize", "minus.square", .tabs)
        case .fullScreen: return ("Full Screen", "arrow.up.left.and.arrow.down.right", .tabs)
        case .lastApp: return ("Last App", "arrow.left.arrow.right", .tabs)
        case .hideApp: return ("Hide App", "eye.slash", .tabs)
        case .snapLeft: return ("Left Half", "rectangle.lefthalf.filled", .arrange)
        case .snapRight: return ("Right Half", "rectangle.righthalf.filled", .arrange)
        case .snapFill: return ("Fill Screen", "rectangle.inset.filled", .arrange)
        case .snapCenter: return ("Center", "rectangle.center.inset.filled", .arrange)
        case .keystroke: return ("Keyboard Shortcut", "keyboard", .custom)
        case .open: return ("Open App, File Or Link", "arrow.up.forward.app", .custom)
        case .typeText: return ("Type Text", "text.cursor", .custom)
        case .shortcut: return ("Run Apple Shortcut", "wand.and.stars", .custom)
        }
    }

    var title: String { info.0 }
    var symbol: String { info.1 }
    var group: ActionGroup { info.2 }
    var needsValue: Bool { group == .custom }
    /// Things for a music or video app. Their value can be the app they are for.
    var isPlayer: Bool { self == .playPause || self == .nextTrack || self == .previousTrack || seconds != nil }

    /// How far a jump in the music or a video goes.
    var seconds: Double? {
        switch self {
        case .skipBack5: return -5
        case .skipBack10: return -10
        case .skipAhead5: return 5
        case .skipAhead10: return 10
        default: return nil
        }
    }

    /// Actions that are nothing more than a standard keyboard shortcut.
    var combo: String? {
        switch self {
        case .lockScreen: return "ctrl+cmd+q"
        case .shotScreen: return "shift+cmd+3"
        case .shotArea: return "shift+cmd+4"
        case .shotTools: return "shift+cmd+5"
        case .spotlight: return "cmd+space"
        case .emoji: return "ctrl+cmd+space"
        case .copy: return "cmd+c"
        case .paste: return "cmd+v"
        case .cut: return "cmd+x"
        case .undo: return "cmd+z"
        case .redo: return "shift+cmd+z"
        case .selectAll: return "cmd+a"
        case .find: return "cmd+f"
        case .save: return "cmd+s"
        case .newTab: return "cmd+t"
        case .closeTab: return "cmd+w"
        case .reopenTab: return "shift+cmd+t"
        case .nextTab: return "ctrl+tab"
        case .previousTab: return "ctrl+shift+tab"
        case .back: return "cmd+["
        case .forward: return "cmd+]"
        case .reload: return "cmd+r"
        case .minimize: return "cmd+m"
        case .fullScreen: return "ctrl+cmd+f"
        case .hideApp: return "cmd+h"
        default: return nil
        }
    }
}

struct PadAction: Codable, Equatable {
    var kind: ActionKind = .none
    /// Shortcut text, path, link, typed text or Apple Shortcut name.
    var value: String = ""
    /// Optional name shown instead of the standard one.
    var label: String = ""

    init(_ kind: ActionKind = .none, _ value: String = "", _ label: String = "") {
        self.kind = kind
        self.value = value
        self.label = label
    }

    var isEmpty: Bool { kind == .none }

    var title: String {
        if !label.isEmpty { return label }
        switch kind {
        case .keystroke:
            return KeyCombo(value)?.pretty ?? "Set A Shortcut"
        case .open:
            if value.isEmpty { return "Choose What To Open" }
            if value.contains("://") { return URL(string: value)?.host ?? value }
            return ((value as NSString).lastPathComponent as NSString).deletingPathExtension
        case .typeText:
            return value.isEmpty ? "Type Text" : String(value.prefix(18))
        case .shortcut:
            return value.isEmpty ? "Choose A Shortcut" : value
        default:
            if kind.isPlayer, let player = PlayerChoice(rawValue: value) { return "\(kind.title), \(player.title)" }
            return kind.title
        }
    }
}

// MARK: - Sliders, buttons, shapes

enum SliderKind: String, Codable, CaseIterable, Identifiable {
    case off, volume, brightness, keyboardLight, scroll, zoom
    case apps, tabs, desktops, undo, seek, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .volume: return "Volume"
        case .brightness: return "Brightness"
        case .keyboardLight: return "Keyboard Light"
        case .scroll: return "Scroll"
        case .zoom: return "Zoom"
        case .apps: return "Switch Apps"
        case .tabs: return "Switch Tabs"
        case .desktops: return "Switch Desktops"
        case .undo: return "Undo And Redo"
        case .seek: return "Skip In Music Or Video"
        case .custom: return "Two Actions Of Your Own"
        }
    }

    var symbol: String {
        switch self {
        case .off: return "circle.dashed"
        case .volume: return "speaker.wave.2.fill"
        case .brightness: return "sun.max.fill"
        case .keyboardLight: return "light.max"
        case .scroll: return "arrow.up.and.down"
        case .zoom: return "plus.magnifyingglass"
        case .apps: return "square.stack.3d.up"
        case .tabs: return "rectangle.stack"
        case .desktops: return "rectangle.split.3x1"
        case .undo: return "arrow.uturn.backward"
        case .seek: return "goforward"
        case .custom: return "slider.vertical.3"
        }
    }

    /// Part of the pad a finger travels for one step. nil means it moves smoothly.
    var step: Double? {
        switch self {
        case .off, .volume, .brightness, .scroll: return nil
        case .keyboardLight, .zoom: return 0.06
        case .seek: return 0.05
        case .undo, .custom: return 0.07
        case .apps, .tabs: return 0.08
        case .desktops: return 0.17
        }
    }
}

struct SliderSlot: Codable, Equatable {
    var kind: SliderKind = .off
    var speed: Double = 1
    var inverted: Bool = false
    var up = PadAction()
    var down = PadAction()

    init(_ kind: SliderKind = .off, speed: Double = 1) {
        self.kind = kind
        self.speed = speed
    }
}

struct PadButton: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var tap = PadAction()
    var hold = PadAction()
    var weight: Double = 1

    init(_ tap: PadAction, hold: PadAction = PadAction()) {
        self.tap = tap
        self.hold = hold
    }
}

struct Pt: Codable, Equatable {
    var x: Double
    var y: Double
}

struct PadShape: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var samples: [[Pt]]
    var action: PadAction
    var on: Bool = true

    init(name: String, samples: [[Pt]], action: PadAction) {
        self.name = name
        self.samples = samples
        self.action = action
    }
}

struct PadLayout: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var name: String = "Everywhere"
    /// Empty for the layout that is used everywhere.
    var apps: [String] = []
    var on: Bool = true
    var left = SliderSlot(.brightness)
    var right = SliderSlot(.volume)
    var bottom = SliderSlot(.off)
    /// Which starting set this layout already got. An older file has none. See `Store.upgrade`.
    var starter: Int = 2
    var buttons: [PadButton] = []
    var shapes: [PadShape] = []
    /// App layouts can also use the shapes of the Everywhere layout.
    var useSharedShapes: Bool = true
    /// What a two finger tap does while the pad is open.
    var twoFingerTap = PadAction()

    static let everywhereID = "everywhere"

    static var everywhere: PadLayout {
        var l = PadLayout()
        l.id = everywhereID
        l.buttons = [
            PadButton(PadAction(.previousTrack), hold: PadAction(.skipBack10)),
            PadButton(PadAction(.playPause), hold: PadAction(.mute)),
            PadButton(PadAction(.nextTrack), hold: PadAction(.skipAhead10)),
        ]
        l.bottom = SliderSlot(.seek)
        l.shapes = StarterShapes.all
        return l
    }
}

// MARK: - Trigger

enum TriggerKey: String, Codable, CaseIterable, Identifiable {
    case leftCommand, rightCommand, leftOption, rightOption
    case leftControl, rightControl, leftShift, rightShift, fn

    var id: String { rawValue }

    /// Device bits that macOS puts in the raw modifier flags.
    var bit: UInt64 {
        switch self {
        case .leftControl: return 0x1
        case .leftShift: return 0x2
        case .rightShift: return 0x4
        case .leftCommand: return 0x8
        case .rightCommand: return 0x10
        case .leftOption: return 0x20
        case .rightOption: return 0x40
        case .rightControl: return 0x2000
        case .fn: return 0x800000
        }
    }

    /// Both sides of the same key.
    var family: UInt64 {
        switch self {
        case .leftCommand, .rightCommand: return 0x18
        case .leftOption, .rightOption: return 0x60
        case .leftControl, .rightControl: return 0x2001
        case .leftShift, .rightShift: return 0x6
        case .fn: return 0x800000
        }
    }

    var title: String {
        switch self {
        case .leftCommand: return "Left ⌘"
        case .rightCommand: return "Right ⌘"
        case .leftOption: return "Left ⌥"
        case .rightOption: return "Right ⌥"
        case .leftControl: return "Left ⌃"
        case .rightControl: return "Right ⌃"
        case .leftShift: return "Left ⇧"
        case .rightShift: return "Right ⇧"
        case .fn: return "fn"
        }
    }

    static let everyBit: UInt64 = TriggerKey.allCases.reduce(0) { $0 | $1.bit }
}

struct Trigger: Codable, Equatable {
    var keys: [TriggerKey] = [.rightCommand]
    var eitherSide: Bool = false
    /// Seconds the key must be down before the pad opens.
    var delay: Double = 0.08

    func matches(_ flags: UInt64) -> Bool {
        guard !keys.isEmpty else { return false }
        let down = flags & TriggerKey.everyBit
        if !eitherSide {
            return down == keys.reduce(UInt64(0)) { $0 | $1.bit }
        }
        var allowed: UInt64 = 0
        for key in keys {
            if down & key.family == 0 { return false }
            allowed |= key.family
        }
        return down & ~allowed == 0
    }

    var title: String {
        if keys.isEmpty { return "No Key" }
        let names = keys.map { key -> String in
            guard eitherSide, key != .fn else { return key.title }
            return String(key.title.suffix(1))
        }
        return names.joined(separator: " + ")
    }
}

// MARK: - Switches, look and feel

struct Switches: Codable, Equatable {
    // The pad
    var leftSlider = true
    var rightSlider = true
    var bottomSlider = true
    var buttons = true
    var holdButtons = true
    var shapes = true
    /// A drawing waits until you let go of the key.
    var onRelease = true
    /// The drawing that comes closest wins, also when it is not very close.
    var closest = true
    var twoFingerTap = false
    // Behaviour
    var appLayouts = true
    var freezePointer = true
    var middleClicks = true
    var plainClicks = false
    var typingCloses = true
    var latch = false
    // Feedback
    var display = true
    var haptics = true
    var sounds = false
    var trail = true
    var results = true
    var animations = true
    /// What you drew turns into the app that opens.
    var opening = true
    // Battery and system
    var restOnLowBattery = false
    var menuBarIcon = true
    var openAtLogin = false
    var autoUpdate = true
    /// A notification when a new version is on its way, and when it is there.
    var updateNotes = true
}

enum ThemeName: String, Codable, CaseIterable, Identifiable {
    case ember, copper, polar, lime, violet, graphite, system, custom
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

enum DisplayStyle: String, Codable, CaseIterable, Identifiable {
    case focused, wholePad
    var id: String { rawValue }
    var title: String { self == .focused ? "Only What I Touch" : "The Whole Pad" }
}

enum DisplayPlace: String, Codable, CaseIterable, Identifiable {
    case bottom, top, pointer
    var id: String { rawValue }
    var title: String {
        switch self {
        case .bottom: return "Bottom"
        case .top: return "Top"
        case .pointer: return "By The Pointer"
        }
    }
}

enum HapticStrength: String, Codable, CaseIterable, Identifiable {
    case light, medium, strong
    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    var pattern: Int32 {
        switch self {
        case .light: return 3
        case .medium: return 4
        case .strong: return 6
        }
    }
}

struct Look: Codable, Equatable {
    var theme: ThemeName = .ember
    var customHex: String = "E5402B"
    var style: DisplayStyle = .focused
    var place: DisplayPlace = .bottom
    var scale: Double = 1
    var opacity: Double = 0.94
    var dots: Bool = true
    var labels: Bool = true
    var drawing: DrawingStyle = .clean
    /// What is behind Gimbal's own window.
    var backdrop: BackdropKind = .sea
    var backdropMoves = true
}

enum BackdropKind: String, Codable, CaseIterable, Identifiable {
    case sea, glow, aurora, stars, orbits, silk, embers, snow, warp, grid, rain, plain
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sea: return "Dot Sea"
        case .grid: return "Neon Grid"
        case .rain: return "Dot Rain"
        default: return rawValue.prefix(1).uppercased() + rawValue.dropFirst()
        }
    }
    /// Nothing in it moves, so it never has to be drawn twice.
    var stands: Bool { self == .glow || self == .plain }
}

/// What you see after drawing something.
enum DrawingStyle: String, Codable, CaseIterable, Identifiable {
    case clean, mine
    var id: String { rawValue }
    var title: String { self == .clean ? "The Clean Drawing" : "My Own Line" }
}

struct Feel: Codable, Equatable {
    /// Width of the side sliders, as a part of the pad.
    var edge: Double = 0.13
    /// Height of the button row and the bottom slider.
    var row: Double = 0.2
    var haptic: HapticStrength = .medium
    /// How sure the app must be about a shape, 0 (easy) to 1 (strict).
    var strictness: Double = 0.5
    /// Seconds a finger rests on a button for its second action.
    var holdTime: Double = 0.45
    var lowBattery: Int = 15
}

struct Config: Codable, Equatable {
    var enabled: Bool = true
    var welcomed: Bool = false
    var trigger = Trigger()
    var switches = Switches()
    var look = Look()
    var feel = Feel()
    /// Apps in which the pad never opens.
    var quietApps: [String] = []
    var layouts: [PadLayout] = [PadLayout.everywhere]
    var parts = PartSettings()
    /// Light, dark or a color, for everything and for one part.
    var skin = Skin()
    var skins: [String: Skin] = [:]
    var players = PlayerSettings()

    func layout(for app: String?) -> PadLayout {
        let base = layouts.first { $0.id == PadLayout.everywhereID } ?? PadLayout.everywhere
        guard switches.appLayouts, let app = app,
              var own = layouts.first(where: { $0.on && $0.apps.contains(app) }) else { return base }
        if own.useSharedShapes {
            let taken = Set(own.shapes.map { $0.name })
            own.shapes += base.shapes.filter { !taken.contains($0.name) }
        }
        return own
    }
}
