import Foundation

/// Hides Apple's own Dock while Gimbal's Dock is on, and puts back exactly what was there.
enum AppleDock {
    private static let app = "com.apple.dock" as CFString
    private static let keys = ["autohide", "autohide-delay", "autohide-time-modifier"]
    /// This file exists for as long as Apple's Dock is hidden by Gimbal.
    private static var note: URL { Store.shared("apple-dock.json") }

    /// True during the trial in the build, which may never change your Dock.
    static var handsOff = false

    static var isHidden: Bool { FileManager.default.fileExists(atPath: note.path) }

    /// What the settings of Apple's Dock really say right now.
    private static var saysHidden: Bool {
        CFPreferencesAppSynchronize(app)
        let hides = CFPreferencesCopyAppValue("autohide" as CFString, app) as? NSNumber
        let delay = CFPreferencesCopyAppValue("autohide-delay" as CFString, app) as? NSNumber
        return hides?.boolValue == true && (delay?.doubleValue ?? 0) >= 100
    }

    /// Returns true when Apple's Dock only just started to go away, which takes a second.
    @discardableResult
    static func hide() -> Bool {
        guard !handsOff else { return false }
        if isHidden {
            // Another program, or a click in System Settings, can bring it back. Then it goes away again.
            guard !saysHidden else { return false }
            putAway()
            return true
        }
        var before: [String: Double] = [:]
        for key in keys {
            if let value = CFPreferencesCopyAppValue(key as CFString, app) as? NSNumber { before[key] = value.doubleValue }
        }
        do {
            try FileManager.default.createDirectory(at: Store.folder, withIntermediateDirectories: true)
            // Written first: without it the old settings could be lost.
            try JSONEncoder().encode(before).write(to: note, options: .atomic)
        } catch {
            NSLog("Gimbal left Apple's Dock alone, because its settings could not be kept: \(error.localizedDescription)")
            return false
        }
        putAway()
        return true
    }

    private static func putAway() {
        CFPreferencesSetAppValue("autohide" as CFString, kCFBooleanTrue, app)
        CFPreferencesSetAppValue("autohide-delay" as CFString, NSNumber(value: 1000), app)
        CFPreferencesSetAppValue("autohide-time-modifier" as CFString, NSNumber(value: 0), app)
        restart()
    }

    static func restore() {
        guard !handsOff, isHidden else { return }
        let before = (try? Data(contentsOf: note)).flatMap { try? JSONDecoder().decode([String: Double].self, from: $0) } ?? [:]
        for key in keys {
            var value: CFPropertyList?
            if let old = before[key] {
                value = key == "autohide" ? (old != 0 ? kCFBooleanTrue : kCFBooleanFalse) : NSNumber(value: old)
            }
            // nil takes the setting away, so macOS uses its own standard again.
            CFPreferencesSetAppValue(key as CFString, value, app)
        }
        restart()
        try? FileManager.default.removeItem(at: note)
    }

    private static func restart() {
        CFPreferencesAppSynchronize(app)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["Dock"]
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }

    /// The apps in Apple's Dock, in the same order.
    static var apps: [String] {
        CFPreferencesAppSynchronize(app)
        let tiles = CFPreferencesCopyAppValue("persistent-apps" as CFString, app) as? [[String: Any]] ?? []
        return tiles.compactMap { ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String }
    }
}
