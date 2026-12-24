import AppKit
import CoreWLAN
import Darwin
import IOKit
import IOKit.ps
import SwiftUI

/// Measures this Mac, and only while something on the screen shows it.
final class Pulse: ObservableObject {
    enum Kind: Hashable { case load, network, graphics, heat, wifi }

    static let shared = Pulse()

    @Published private(set) var cpu = 0.0
    @Published private(set) var memory = 0.0
    @Published private(set) var graphics: Double?
    @Published private(set) var down = 0.0
    @Published private(set) var up = 0.0
    @Published private(set) var cpuPast: [Double] = []
    @Published private(set) var downPast: [Double] = []
    @Published private(set) var heat: Double?
    @Published private(set) var fan: Double?
    @Published private(set) var signal: Int?
    @Published private(set) var speed: Double = 0

    private var wanted: [Kind: Int] = [:]
    private var timer: Timer?
    private let host = mach_host_self()
    private var lastTicks: (busy: Double, all: Double)?
    private var lastBytes: (down: UInt64, up: UInt64, at: Date)?
    private(set) var asleep = false

    func want(_ kind: Kind) {
        wanted[kind, default: 0] += 1
        run()
    }

    func enough(_ kind: Kind) {
        wanted[kind] = max(0, (wanted[kind] ?? 0) - 1)
        run()
    }

    /// Nothing is measured while the display sleeps or the Mac is locked.
    func sleep(_ sleeping: Bool) {
        asleep = sleeping
        run()
    }

    private func needs(_ kind: Kind) -> Bool { (wanted[kind] ?? 0) > 0 }

    private func run() {
        let active = !asleep && wanted.values.contains { $0 > 0 }
        if active && timer == nil {
            let slow = ProcessInfo.processInfo.isLowPowerModeEnabled
            let new = Timer(timeInterval: slow ? 6 : 2.5, repeats: true) { [weak self] _ in self?.measure() }
            new.tolerance = 0.8
            RunLoop.main.add(new, forMode: .common)
            timer = new
            measure()
        } else if !active, let old = timer {
            old.invalidate()
            timer = nil
            lastTicks = nil
            lastBytes = nil
        }
    }

    private func measure() {
        if needs(.load) {
            readProcessor()
            memory = Pulse.usedMemory(host) / Double(ProcessInfo.processInfo.physicalMemory)
        }
        if needs(.network) { readNetwork() }
        if needs(.graphics) { graphics = Pulse.graphicsLoad() }
        if needs(.heat) {
            heat = Heat.shared.processor()
            fan = Heat.shared.fan()
        }
        if needs(.wifi) {
            let face = CWWiFiClient.shared().interface()
            let strength = face?.rssiValue() ?? 0
            signal = strength == 0 ? nil : strength
            speed = face?.transmitRate() ?? 0
        }
    }

    private func readProcessor() {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }
        let t = info.cpu_ticks
        let busy = Double(t.0) + Double(t.1) + Double(t.3)
        let all = busy + Double(t.2)
        if let last = lastTicks, all > last.all {
            cpu = min(1, max(0, (busy - last.busy) / (all - last.all)))
            cpuPast = Array((cpuPast + [cpu]).suffix(60))
        }
        lastTicks = (busy, all)
    }

    /// Counted the way Activity Monitor counts Memory Used.
    private static func usedMemory(_ host: host_t) -> Double {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let own = Double(info.internal_page_count) - Double(info.purgeable_count)
        let pages = own + Double(info.wire_count) + Double(info.compressor_page_count)
        return max(0, pages) * Double(getpagesize())
    }

    private func readNetwork() {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return }
        defer { freeifaddrs(first) }
        var gotDown: UInt64 = 0, gotUp: UInt64 = 0
        var next = first
        while let here = next {
            next = here.pointee.ifa_next
            guard let address = here.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK),
                  String(cString: here.pointee.ifa_name).hasPrefix("en"),
                  let data = here.pointee.ifa_data else { continue }
            let numbers = data.assumingMemoryBound(to: if_data.self).pointee
            gotDown += UInt64(numbers.ifi_ibytes)
            gotUp += UInt64(numbers.ifi_obytes)
        }
        let now = Date()
        if let last = lastBytes {
            let time = max(0.1, now.timeIntervalSince(last.at))
            // The counters start over after 4 GB.
            down = gotDown >= last.down ? Double(gotDown - last.down) / time : down
            up = gotUp >= last.up ? Double(gotUp - last.up) / time : up
            downPast = Array((downPast + [down]).suffix(60))
        }
        lastBytes = (gotDown, gotUp, now)
    }

    private static func graphicsLoad() -> Double? {
        var list: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &list) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(list) }
        var best: Double?
        while case let service = IOIteratorNext(list), service != 0 {
            let found = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)
            if let numbers = found?.takeRetainedValue() as? [String: Any],
               let load = numbers["Device Utilization %"] as? Double {
                best = max(best ?? 0, load / 100)
            }
            IOObjectRelease(service)
        }
        return best
    }

    // MARK: Things that hardly change

    static var disk: (free: Double, total: Double) {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
        let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys)
        return (Double(values?.volumeAvailableCapacityForImportantUsage ?? 0), Double(values?.volumeTotalCapacity ?? 1))
    }

    static func number(_ name: String) -> Int {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : 0
    }

    /// 1 is normal, 2 is a warning, 4 is critical.
    static var pressure: Int { number("kern.memorystatus_vm_pressure_level") }

    static var started: Date {
        var time = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0 else { return Date() }
        return Date(timeIntervalSince1970: Double(time.tv_sec))
    }
}

/// Keeps a measurement running for as long as a view can be seen.
struct Needs: ViewModifier {
    @Environment(\.shown) private var shown
    @State private var there = false
    @State private var asked = false
    let kinds: [Pulse.Kind]

    func body(content: Content) -> some View {
        content
            .onAppear {
                there = true
                ask(shown)
            }
            .onDisappear {
                there = false
                ask(false)
            }
            .onChange(of: shown) { now in ask(now && there) }
    }

    private func ask(_ now: Bool) {
        guard now != asked else { return }
        asked = now
        for kind in kinds { if now { Pulse.shared.want(kind) } else { Pulse.shared.enough(kind) } }
    }
}

extension View {
    func needs(_ kinds: Pulse.Kind...) -> some View { modifier(Needs(kinds: kinds)) }
}

/// The battery. macOS says when something changes, so nothing has to look.
final class Power: ObservableObject {
    static let shared = Power()
    @Published private(set) var percent: Int?
    @Published private(set) var charging = false
    @Published private(set) var plugged = false
    /// Minutes until empty or full.
    @Published private(set) var minutes: Int?
    var onPlug: ((Bool) -> Void)?
    private var source: CFRunLoopSource?

    init() {
        read()
        let me = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ info in
            guard let info = info else { return }
            Unmanaged<Power>.fromOpaque(info).takeUnretainedValue().read()
        }, me)?.takeRetainedValue()
        if let source = source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    private func read() {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return }
        for source in list {
            guard let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let now = info[kIOPSCurrentCapacityKey] as? Int else { continue }
            let most = info[kIOPSMaxCapacityKey] as? Int ?? 100
            let nowPlugged = info[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            let nowCharging = info[kIOPSIsChargingKey] as? Bool ?? false
            let time = info[nowCharging ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int ?? -1
            let new = most > 0 ? now * 100 / most : now
            if percent != new { percent = new }
            if charging != nowCharging { charging = nowCharging }
            let left = time > 0 ? time : nil
            if minutes != left { minutes = left }
            if plugged != nowPlugged {
                plugged = nowPlugged
                onPlug?(nowPlugged)
            }
        }
    }

    var symbol: String {
        if charging || plugged { return "battery.100.bolt" }
        switch percent ?? 0 {
        case ..<13: return "battery.0"
        case ..<38: return "battery.25"
        case ..<63: return "battery.50"
        case ..<88: return "battery.75"
        default: return "battery.100"
        }
    }

    var line: String {
        guard let m = minutes else { return plugged ? "Plugged In" : "On Battery" }
        return "\(m / 60)h \(m % 60)m \(charging ? "To Full" : "Left")"
    }
}

/// Reads the sensors of an Intel Mac. Only reads, and never needs an administrator.
final class Heat {
    static let shared = Heat()
    private var port: io_connect_t = 0

    private struct Version { var a: UInt8 = 0, b: UInt8 = 0, c: UInt8 = 0, d: UInt8 = 0; var release: UInt16 = 0 }
    private struct Limit { var version: UInt16 = 0, length: UInt16 = 0; var cpu: UInt32 = 0, gpu: UInt32 = 0, memory: UInt32 = 0 }
    private struct About { var size: UInt32 = 0, type: UInt32 = 0; var attributes: UInt8 = 0 }
    private typealias Bytes = (
        UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
        UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8)
    private struct Ask {
        var key: UInt32 = 0
        var version = Version()
        var limit = Limit()
        var about = About()
        var padding: UInt16 = 0
        var result: UInt8 = 0
        var status: UInt8 = 0
        var command: UInt8 = 0
        var data: UInt32 = 0
        var bytes: Bytes = (
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    }

    init() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return }
        if IOServiceOpen(service, mach_task_self_, 0, &port) != KERN_SUCCESS { port = 0 }
        IOObjectRelease(service)
    }

    func processor() -> Double? {
        for key in ["TC0P", "TC0E", "TC0F", "TC0D", "TC1C"] {
            if let value = read(key), value > 5, value < 120 { return value }
        }
        return nil
    }

    func fan() -> Double? { read("F0Ac") }

    private func read(_ name: String) -> Double? {
        guard port != 0, MemoryLayout<Ask>.stride == 80 else { return nil }
        var ask = Ask()
        ask.key = name.utf8.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        ask.command = 9
        guard let about = call(ask) else { return nil }
        let size = about.about.size, type = about.about.type
        ask.about.size = size
        ask.command = 5
        guard let answer = call(ask) else { return nil }
        let b = answer.bytes
        switch (type, size) {
        case (0x73703738, 2): return Double(Int16(bitPattern: UInt16(b.0) << 8 | UInt16(b.1))) / 256  // sp78
        case (0x66706532, 2): return Double(UInt16(b.0) << 8 | UInt16(b.1)) / 4  // fpe2
        case (0x666C7420, 4):  // flt
            let bits = UInt32(b.0) | UInt32(b.1) << 8 | UInt32(b.2) << 16 | UInt32(b.3) << 24
            return Double(Float(bitPattern: bits))
        default: return nil
        }
    }

    private func call(_ ask: Ask) -> Ask? {
        var input = ask
        var output = Ask()
        var size = MemoryLayout<Ask>.stride
        let result = IOConnectCallStructMethod(port, 2, &input, MemoryLayout<Ask>.stride, &output, &size)
        return result == KERN_SUCCESS && output.result == 0 ? output : nil
    }
}
