import AppKit

// MARK: - Light, dark or a color

enum SkinMode: String, Codable, CaseIterable, Identifiable {
    case system, dark, light, color
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "Like My Mac"
        case .dark: return "Dark"
        case .light: return "Light"
        case .color: return "A Color"
        }
    }
}

/// How dark or light one part of Gimbal is.
struct Skin: Codable, Equatable {
    var mode: SkinMode = .dark
    var hex: String = "2A1512"

    /// nil follows the Mac.
    var appearance: NSAppearance? {
        switch mode {
        case .system: return nil
        case .dark: return NSAppearance(named: .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        // Letters on a color have to be readable, so they follow how light it is.
        case .color: return NSAppearance(named: needsWhite ? .darkAqua : .aqua)
        }
    }

    /// The color itself, when you chose one.
    var paint: NSColor? { mode == .color ? NSColor(hex: hex) : nil }

    var needsWhite: Bool { (Tint(hex: hex) ?? Tint(r: 0, g: 0, b: 0)).wantsWhite }
}

/// The places that can have a look of their own.
enum SkinPlace: String, CaseIterable, Identifiable {
    case settings, trackpad, dock, island, widgets, menuBar, windows, clipboard, files, cargo, colors
    var id: String { rawValue }
    var title: String {
        switch self {
        case .settings: return "This Window"
        case .trackpad: return "Trackpad Display"
        case .windows: return "Window Glass"
        default: return Part(rawValue: rawValue)?.title ?? rawValue
        }
    }
    var part: Part? { Part(rawValue: rawValue) }
}

extension Config {
    func skin(of place: SkinPlace) -> Skin { skins[place.rawValue] ?? skin }
}

// MARK: - Music and video

/// The app that play, next and skip are for.
enum PlayerChoice: String, Codable, CaseIterable, Identifiable {
    case auto, spotify, music, tv, vlc, quicktime
    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Whatever Plays"
        case .spotify: return "Spotify"
        case .music: return "Apple Music"
        case .tv: return "Apple TV"
        case .vlc: return "VLC"
        case .quicktime: return "QuickTime"
        }
    }

    /// The bundle identifier, or nil for whatever plays.
    var app: String? {
        switch self {
        case .auto: return nil
        case .spotify: return "com.spotify.client"
        case .music: return "com.apple.Music"
        case .tv: return "com.apple.TV"
        case .vlc: return "org.videolan.vlc"
        case .quicktime: return "com.apple.QuickTimePlayerX"
        }
    }
}

struct PlayerSettings: Codable, Equatable {
    var everywhere: PlayerChoice = .auto
    /// Differs from `everywhere` only when you say so. nil is the same.
    var trackpad: PlayerChoice?
    /// The Now Playing card in the Dock, the notch, the menu bar and on the desktop.
    var cards: PlayerChoice?

    var forTrackpad: PlayerChoice { trackpad ?? everywhere }
    var forCards: PlayerChoice { cards ?? everywhere }
}
