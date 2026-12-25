import AppKit

/// Makes the screen a white lamp for a scan: as bright as it goes, without Night Shift and without True Tone.
/// Afterwards everything is exactly as it was. That is also on disk, so even a crash cannot leave your screen changed.
enum Lamp {
    struct Before: Codable, Equatable {
        var level: Double?
        var trueTone = false
        var nightShift = false
    }

    private static var file: URL { Store.shared("screen-before-scan.json") }
    private static var before: Before?

    static func on(full: Bool) {
        guard before == nil else {
            if full { Light.set(1) }
            return
        }
        // A scan that ended badly comes first, or its white screen would count as yours.
        repair()
        let now = Before(level: full ? Light.level : nil, trueTone: tone.on, nightShift: night.on)
        before = now
        if let data = try? JSONEncoder().encode(now) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        // What is off stays off.
        if now.trueTone { tone.set(false) }
        if now.nightShift { night.set(false) }
        if now.level != nil { Light.set(1) }
    }

    /// The Mac follows the light in the room, and a thing in front of the sensor looks like a dark room.
    static func keep() {
        guard before?.level != nil, let now = Light.level, now < 0.985 else { return }
        Light.set(1)
    }

    static func off() {
        guard let old = before else { return }
        before = nil
        give(old)
    }

    /// After a crash. Only when no scan is running anymore.
    static func repair() {
        guard let data = try? Data(contentsOf: file), let old = try? JSONDecoder().decode(Before.self, from: data) else { return }
        give(old)
    }

    private static func give(_ old: Before) {
        if old.trueTone { tone.set(true) }
        if old.nightShift { night.set(true) }
        if let level = old.level { Light.set(level) }
        try? FileManager.default.removeItem(at: file)
    }

    // MARK: Night Shift and True Tone

    private static let library = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY)
    private static let tone = Mood("CBTrueToneClient")
    private static let night = Mood("CBBlueLightClient")

    private final class Mood {
        private typealias Ask = @convention(c) (AnyObject, Selector) -> Bool
        private typealias Tell = @convention(c) (AnyObject, Selector, Bool) -> Bool
        private typealias Fill = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
        private let client: NSObject?

        init(_ name: String) {
            _ = Lamp.library
            client = (NSClassFromString(name) as? NSObject.Type)?.init()
        }

        var on: Bool {
            guard let client = client else { return false }
            let ask = NSSelectorFromString("enabled"), status = NSSelectorFromString("getBlueLightStatus:")
            if client.responds(to: status) {
                var raw = [UInt8](repeating: 0, count: 128)
                let good = raw.withUnsafeMutableBytes { unsafeBitCast(client.method(for: status), to: Fill.self)(client, status, $0.baseAddress!) }
                return good && Lamp.nightIsOn(raw)
            }
            guard client.responds(to: ask) else { return false }
            return unsafeBitCast(client.method(for: ask), to: Ask.self)(client, ask)
        }

        func set(_ on: Bool) {
            let tell = NSSelectorFromString("setEnabled:")
            guard let client = client, client.responds(to: tell) else { return }
            _ = unsafeBitCast(client.method(for: tell), to: Tell.self)(client, tell, on)
        }
    }

    /// The first byte only says that Night Shift works on this Mac. The second one says that it is on.
    static func nightIsOn(_ status: [UInt8]) -> Bool { status.count > 1 && status[1] == 1 }
}
