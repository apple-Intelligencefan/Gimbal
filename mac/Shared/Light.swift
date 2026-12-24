import AppKit

/// Reads and sets the brightness of the built in display.
enum Light {
    private typealias Get = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (UInt32, Float) -> Int32

    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let getter: Get? = {
        guard let library = library, let s = dlsym(library, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(s, to: Get.self)
    }()
    private static let setter: Set? = {
        guard let library = library, let s = dlsym(library, "DisplayServicesSetBrightness") else { return nil }
        return unsafeBitCast(s, to: Set.self)
    }()

    static var display: UInt32 {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var count: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &count)
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    static var level: Double? {
        var value: Float = 0
        guard let getter = getter, getter(display, &value) == 0 else { return nil }
        return Double(value)
    }

    static func set(_ level: Double) {
        _ = setter?(display, Float(min(1, max(0, level))))
    }
}

/// Hears about a new brightness from everywhere: the keys, the Touch Bar, Control Center and Gimbal itself.
enum LightWatch {
    private typealias Heard = @convention(c) (UnsafeRawPointer?, UnsafeRawPointer?, UnsafeRawPointer?, UnsafeRawPointer?, UnsafeRawPointer?) -> Void
    private typealias Listen = @convention(c) (UInt32, UInt, Heard) -> Int32
    private static var listening = false
    private static var jump = LightJump()
    /// Only for a change that somebody made. The slow drift with the light in the room stays quiet.
    static var onChange: ((Double) -> Void)? {
        didSet { if onChange != nil { start() } }
    }

    private static func start() {
        guard !listening, let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let s = dlsym(library, "DisplayServicesRegisterForBrightnessChangeNotifications") else { return }
        listening = true
        if let level = Light.level { _ = jump.take(level, at: ProcessInfo.processInfo.systemUptime) }
        let id = UInt32(Light.display)
        _ = unsafeBitCast(s, to: Listen.self)(id, UInt(id), { _, _, _, _, _ in DispatchQueue.main.async { LightWatch.heard() } })
    }

    private static func heard() {
        guard let tell = onChange, let level = Light.level else { return }
        if jump.take(level, at: ProcessInfo.processInfo.systemUptime) { tell(level) }
    }
}

/// Tells a hand on a slider from a Mac that follows the light in the room. A hand is quick.
struct LightJump {
    private var from: Double?
    private var since = 0.0
    private var last = 0.0
    private var until = 0.0

    mutating func take(_ level: Double, at time: Double) -> Bool {
        defer { last = level }
        guard let start = from else {
            from = level
            since = time
            return false
        }
        if time - since > 0.4 {
            from = last
            since = time
        }
        if abs(level - (time == since ? last : start)) >= 0.05 { until = time + 1 }
        return time < until
    }
}
