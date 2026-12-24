import CoreGraphics
import Foundation

/// A keyboard shortcut written as text, such as "shift+cmd+t".
struct KeyCombo {
    let code: UInt16
    let flags: CGEventFlags
    let key: String

    static let codes: [String: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26,
        "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35,
        "return": 36, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43,
        "/": 44, "n": 45, "m": 46, ".": 47, "tab": 48, "space": 49, "`": 50, "delete": 51,
        "escape": 53, "f5": 96, "f6": 97, "f7": 98, "f3": 99, "f8": 100, "f9": 101,
        "f11": 103, "f10": 109, "f12": 111, "home": 115, "pageup": 116, "fdelete": 117,
        "f4": 118, "end": 119, "f2": 120, "pagedown": 121, "f1": 122,
        "left": 123, "right": 124, "down": 125, "up": 126,
    ]

    static let names: [UInt16: String] = {
        var out: [UInt16: String] = [:]
        for (name, code) in codes { out[code] = name }
        return out
    }()

    private static let glyphs: [String: String] = [
        "return": "↩", "tab": "⇥", "space": "Space", "delete": "⌫", "escape": "Esc",
        "fdelete": "⌦", "left": "←", "right": "→", "up": "↑", "down": "↓",
        "home": "Home", "end": "End", "pageup": "Page Up", "pagedown": "Page Down",
    ]

    init?(_ text: String) {
        var flags: CGEventFlags = []
        var found: String?
        for part in text.lowercased().split(separator: "+").map(String.init) {
            switch part {
            case "cmd": flags.insert(.maskCommand)
            case "shift": flags.insert(.maskShift)
            case "alt": flags.insert(.maskAlternate)
            case "ctrl": flags.insert(.maskControl)
            default: found = part
            }
        }
        guard let key = found, let code = KeyCombo.codes[key] else { return nil }
        // Arrow and function keys carry the fn flag on a real keyboard.
        if code >= 96 { flags.insert(.maskSecondaryFn) }
        self.key = key
        self.code = code
        self.flags = flags
    }

    var pretty: String {
        var out = ""
        if flags.contains(.maskControl) { out += "⌃" }
        if flags.contains(.maskAlternate) { out += "⌥" }
        if flags.contains(.maskShift) { out += "⇧" }
        if flags.contains(.maskCommand) { out += "⌘" }
        return out + (KeyCombo.glyphs[key] ?? key.uppercased())
    }

    static func text(code: UInt16, control: Bool, option: Bool, shift: Bool, command: Bool) -> String? {
        guard let name = names[code] else { return nil }
        var parts: [String] = []
        if control { parts.append("ctrl") }
        if option { parts.append("alt") }
        if shift { parts.append("shift") }
        if command { parts.append("cmd") }
        parts.append(name)
        return parts.joined(separator: "+")
    }
}
