import Foundation

/// What is at the top of the screen, right where the camera looks from. Color Scan starts there, and it looks different on every Mac.
enum Crown: Equatable {
    /// A piece of the screen is missing, with the camera in it.
    case notch(width: Double, height: Double)
    /// No missing piece, but Gimbal's own pill hangs there.
    case island(width: Double, height: Double)
    /// Nothing on the screen. The camera is in the edge above it.
    case webcam
    /// The camera is not above this screen at all.
    case away(name: String)

    struct Facts {
        /// The width of the missing piece, or 0.
        var notch = 0.0
        /// The height of the menu bar, or of the missing piece.
        var bar = 24.0
        /// Gimbal's Notch is switched on, and this is how wide its pill is.
        var island: Double?
        var ownScreen = true
        var ownCamera = true
        var camera = ""
        var screen = ""
    }

    static func find(_ facts: Facts) -> Crown {
        // Some displays have a camera in their edge too, and call it by their own name.
        let above = facts.ownScreen && facts.ownCamera
            || !facts.ownScreen && !facts.ownCamera && !facts.screen.isEmpty && facts.camera.localizedCaseInsensitiveContains(facts.screen)
        guard above else { return .away(name: facts.camera.isEmpty ? "The Camera" : facts.camera) }
        if facts.notch > 0 { return .notch(width: facts.notch, height: facts.bar) }
        if let width = facts.island { return .island(width: max(120, width), height: max(22, facts.bar)) }
        return .webcam
    }

    /// The Mac's own camera, or one that you connected? Many Intel Macs have theirs on a USB line inside, so that alone says nothing.
    static func ownCamera(transport: Int32, name: String, model: String) -> Bool {
        if transport == 0x626C_746E { return true }
        return transport == 0x7573_6220 && model.contains("VendorID_1452") && name.hasPrefix("FaceTime") && !name.contains("Display")
    }

    /// The black piece that is there before anything happens.
    var rest: (width: Double, height: Double)? {
        switch self {
        case .notch(let w, let h): return (w, h)
        case .island(let w, let h): return (w, h)
        default: return nil
        }
    }

    /// Where the waves and the paint come out: how far from the top, and how wide.
    func mouth(_ height: Double) -> (y: Double, width: Double) {
        switch self {
        case .notch(let w, let h): return (h + Crown.hang, w + Crown.wider)
        case .island(let w, let h): return (h + Crown.hang, w + Crown.wider)
        case .webcam: return (-6, 0)
        case .away: return (height * 0.36, 0)
        }
    }

    /// How much the black piece grows while it scans.
    static let hang = 44.0, wider = 150.0

    var isAway: Bool {
        if case .away = self { return true }
        return false
    }
}
