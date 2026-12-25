import Foundation

/// The color sensor next to the camera of many Macs. It is there for True Tone, and measures light far better than a camera.
/// It only sees how much light there is and which color it has, never a picture.
final class LightSensor {
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias List = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias Property = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias Conforms = @convention(c) (AnyObject, UInt32, UInt32) -> Bool
    private typealias Event = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias Figure = @convention(c) (AnyObject, UInt32) -> Double

    /// Nothing on a Mac without one.
    static let shared: LightSensor? = LightSensor()

    private let client: AnyObject
    private let sensor: AnyObject
    private let event: Event
    private let figure: Figure
    private static let light: Int64 = 12

    private init?() {
        guard let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return nil }
        func find<T>(_ name: String, _ type: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: type) } }
        guard let create = find("IOHIDEventSystemClientCreate", Create.self), let list = find("IOHIDEventSystemClientCopyServices", List.self),
              let property = find("IOHIDServiceClientCopyProperty", Property.self), let conforms = find("IOHIDServiceClientConformsTo", Conforms.self),
              let event = find("IOHIDServiceClientCopyEvent", Event.self), let figure = find("IOHIDEventGetFloatValue", Figure.self),
              let client = create(kCFAllocatorDefault)?.takeRetainedValue(), let all = list(client)?.takeRetainedValue() as? [AnyObject] else { return nil }
        self.client = client
        self.event = event
        self.figure = figure
        func reads(_ one: AnyObject) -> Bool {
            guard conforms(one, 0x20, 0x41) || conforms(one, 0xFF00, 4), let now = event(one, LightSensor.light, 0, 0)?.takeRetainedValue() else { return false }
            // An old one only knows how much light there is, and leaves the color at nothing.
            if let color = property(one, "ColorSupport" as CFString)?.takeRetainedValue() as? NSNumber, color.boolValue { return true }
            return LightSensor.glow(now, figure).x > 0 && LightSensor.glow(now, figure).z > 0
        }
        guard let one = all.first(where: reads) else { return nil }
        sensor = one
    }

    private static func glow(_ event: AnyObject, _ figure: Figure) -> Glow {
        func field(_ n: UInt32) -> Double { figure(event, 12 << 16 | n) }
        return Glow(x: field(7), y: field(8), z: field(9))
    }

    func read() -> Glow? {
        guard let now = event(sensor, LightSensor.light, 0, 0)?.takeRetainedValue() else { return nil }
        let glow = LightSensor.glow(now, figure)
        return glow.x.isFinite && glow.y.isFinite && glow.z.isFinite ? glow : nil
    }
}
