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
}

/// The colors of one theme. `warm` is where a dot meter starts, `hot` is where it ends.
struct Palette {
    let hot: NSColor
    let warm: NSColor

    static let ink = NSColor(hex: "0E0B0A")
    static let panel = NSColor(hex: "181211")
    static let raised = NSColor(hex: "221917")
    static let sand = NSColor(hex: "F3E9E1")
    static let muted = NSColor(hex: "A08F85")
    static let dot = NSColor(hex: "4A3A34")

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
        color.blended(withFraction: 0.45, of: Palette.dot) ?? color
    }

    func mix(_ t: Double) -> NSColor {
        warm.blended(withFraction: CGFloat(min(1, max(0, t))), of: hot) ?? hot
    }
}
