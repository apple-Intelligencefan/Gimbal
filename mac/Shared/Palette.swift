import AppKit

extension NSColor {
    convenience init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        let value = UInt32(clean, radix: 16) ?? 0xE5402B
        self.init(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }

    var hex: String {
        let c = usingColorSpace(.sRGB) ?? self
        let r = Int((c.redComponent * 255).rounded())
        let g = Int((c.greenComponent * 255).rounded())
        let b = Int((c.blueComponent * 255).rounded())
        return String(format: "%02X%02X%02X", r, g, b)
    }

    /// One color for a dark window and one for a light window.
    static func both(_ dark: String, _ light: String) -> NSColor { both(NSColor(hex: dark), NSColor(hex: light)) }

    static func both(_ dark: NSColor, _ light: NSColor) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .aqua ? light : dark }
    }

    /// The color it is right now, in the window that is being drawn. Needed before mixing it.
    var flat: NSColor { usingColorSpace(.sRGB) ?? self }
}

/// The colors of one theme. `warm` is where a dot meter starts, `hot` is where it ends.
struct Palette {
    let hot: NSColor
    let warm: NSColor

    static let ink = NSColor.both("0E0B0A", "FBF6F2")
    static let panel = NSColor.both("181211", "F3EAE3")
    static let raised = NSColor.both("221917", "E9DCD2")
    static let sand = NSColor.both("F3E9E1", "2A1D18")
    static let muted = NSColor.both("A08F85", "77645A")
    static let dot = NSColor.both("4A3A34", "D2BFB3")
    /// A thin layer on top of glass: white on dark, black on light.
    static let veil = NSColor.both(.white, NSColor(hex: "2A1D18"))

    init(_ look: Look) {
        switch look.theme {
        case .ember: self.init("E5402B", "D98A5B")
        case .copper: self.init("D98A5B", "9C5535")
        case .polar: self.init("7CC4F2", "4668C9")
        case .lime: self.init("BFE070", "5F9440")
        case .violet: self.init("B79BF5", "6A4CC4")
        case .graphite: self.init("E4DFD9", "8A847E")
        case .system:
            let base = NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? NSColor(hex: "E5402B")
            self.init(hot: base, warm: Palette.soft(base))
        case .custom:
            let base = NSColor(hex: look.customHex)
            self.init(hot: base, warm: Palette.soft(base))
        }
    }

    private init(hot: NSColor, warm: NSColor) {
        self.hot = hot
        self.warm = warm
    }

    private init(_ hot: String, _ warm: String) {
        self.init(hot: NSColor(hex: hot), warm: NSColor(hex: warm))
    }

    private static func soft(_ color: NSColor) -> NSColor {
        color.blended(withFraction: 0.45, of: NSColor(hex: "4A3A34")) ?? color
    }

    func mix(_ t: Double) -> NSColor {
        warm.blended(withFraction: CGFloat(min(1, max(0, t))), of: hot) ?? hot
    }
}
