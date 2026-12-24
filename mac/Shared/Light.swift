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

    private static var display: UInt32 {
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
