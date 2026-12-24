import CoreFoundation
import Foundation

struct Finger {
    let id: Int32
    let x: Double
    let y: Double
}

private typealias ContactCallback = @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
private typealias CreateList = @convention(c) () -> UnsafeMutableRawPointer?
private typealias SetCallback = @convention(c) (UnsafeMutableRawPointer, ContactCallback) -> Void
private typealias StartDevice = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
private typealias StopDevice = @convention(c) (UnsafeMutableRawPointer) -> Int32
private typealias DeviceID = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32
private typealias SurfaceSize = @convention(c) (
    UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32
private typealias CreateActuator = @convention(c) (UInt64) -> UnsafeMutableRawPointer?
private typealias OpenActuator = @convention(c) (UnsafeMutableRawPointer) -> Int32
private typealias Actuate = @convention(c) (UnsafeMutableRawPointer, Int32, UInt32, Float, Float) -> Int32

/// Runs on the trackpad's own thread. Copies the few numbers that matter and hands them to the main thread.
private func contactFrame(
    _ device: UnsafeMutableRawPointer?, _ data: UnsafeMutableRawPointer?,
    _ count: Int32, _ time: Double, _ frame: Int32
) -> Int32 {
    var fingers: [Finger] = []
    if let data = data, count > 0 && count < 32 {
        // Every touch is a 96 byte record.
        for i in 0..<Int(count) {
            let touch = UnsafeRawPointer(data + i * 96)
            let state = touch.load(fromByteOffset: 20, as: Int32.self)
            guard state >= 3 && state <= 5 else { continue }
            fingers.append(Finger(
                id: touch.load(fromByteOffset: 16, as: Int32.self),
                x: Double(touch.load(fromByteOffset: 32, as: Float.self)),
                y: Double(touch.load(fromByteOffset: 36, as: Float.self))))
        }
    }
    let source = Int(bitPattern: device)
    let now = fingers
    DispatchQueue.main.async { TouchReader.shared.receive(now, from: source) }
    return 0
}

/// Reads finger positions from the trackpad, and only while somebody asks for them.
final class TouchReader {
    static let shared = TouchReader()

    /// Called on the main thread for every frame.
    var onFrame: (([Finger]) -> Void)?
    /// Width divided by height of the trackpad in use.
    private(set) var aspect = 1.6
    private(set) var running = false

    private let library: UnsafeMutableRawPointer?
    private var list: CFArray?
    private var devices: [UnsafeMutableRawPointer] = []
    private var actuators: [UnsafeMutableRawPointer] = []
    private var knownIDs: [UInt64] = []
    private var listedAt = Date.distantPast
    private var owner = 0
    private var pendingStop: DispatchWorkItem?

    private init() {
        library = dlopen(
            "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY)
    }

    var available: Bool { library != nil && symbol("MTDeviceCreateList") != nil }

    private func symbol(_ name: String) -> UnsafeMutableRawPointer? {
        guard let library = library else { return nil }
        return dlsym(library, name)
    }

    /// Finds trackpads again now and then, so a Magic Trackpad that was just connected also works.
    private func findDevices() {
        if !devices.isEmpty && Date().timeIntervalSince(listedAt) < 20 { return }
        guard let create = symbol("MTDeviceCreateList") else { return }
        let make = unsafeBitCast(create, to: CreateList.self)
        guard let raw = make() else { return }
        let found = Unmanaged<CFArray>.fromOpaque(raw).takeRetainedValue()
        listedAt = Date()
        var fresh: [UnsafeMutableRawPointer] = []
        for i in 0..<CFArrayGetCount(found) {
            guard let item = CFArrayGetValueAtIndex(found, i) else { continue }
            fresh.append(UnsafeMutableRawPointer(mutating: item))
        }
        // Same trackpads as before: keep what is already open, so nothing piles up over the day.
        let ids = fresh.map { deviceID($0) }
        if !devices.isEmpty && ids == knownIDs { return }
        closeActuators()
        list = found
        devices = fresh
        knownIDs = ids
        if let first = devices.first, let size = symbol("MTDeviceGetSensorSurfaceDimensions") {
            var w: Int32 = 0, h: Int32 = 0
            _ = unsafeBitCast(size, to: SurfaceSize.self)(first, &w, &h)
            if w > 0 && h > 0 { aspect = min(2.4, max(1.0, Double(w) / Double(h))) }
        }
        openActuators()
    }

    func start() {
        pendingStop?.cancel()
        pendingStop = nil
        guard !running else { return }
        findDevices()
        guard let add = symbol("MTRegisterContactFrameCallback"), let go = symbol("MTDeviceStart") else { return }
        let register = unsafeBitCast(add, to: SetCallback.self)
        let begin = unsafeBitCast(go, to: StartDevice.self)
        for device in devices {
            register(device, contactFrame)
            _ = begin(device, 0)
        }
        running = !devices.isEmpty
        owner = 0
    }

    /// Keeps reading for a moment, so pressing the key twice in a row stays instant.
    func stop(after seconds: Double = 2) {
        pendingStop?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.stopNow() }
        pendingStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func stopNow() {
        pendingStop?.cancel()
        pendingStop = nil
        guard running else { return }
        if let remove = symbol("MTUnregisterContactFrameCallback"), let halt = symbol("MTDeviceStop") {
            let unregister = unsafeBitCast(remove, to: SetCallback.self)
            let end = unsafeBitCast(halt, to: StopDevice.self)
            for device in devices {
                unregister(device, contactFrame)
                _ = end(device)
            }
        }
        running = false
        owner = 0
    }

    /// Forces a fresh search after the Mac wakes up.
    func forgetDevices() {
        stopNow()
        listedAt = .distantPast
        knownIDs = []
    }

    fileprivate func receive(_ fingers: [Finger], from source: Int) {
        guard running else { return }
        // With two trackpads connected, the one that was touched first has the word.
        if owner == 0 && !fingers.isEmpty { owner = source }
        guard owner == source else { return }
        if fingers.isEmpty { owner = 0 }
        onFrame?(fingers)
    }

    // MARK: Ticks in the trackpad

    private func deviceID(_ device: UnsafeMutableRawPointer) -> UInt64 {
        var id: UInt64 = 0
        guard let get = symbol("MTDeviceGetDeviceID") else { return 0 }
        _ = unsafeBitCast(get, to: DeviceID.self)(device, &id)
        return id
    }

    private func openActuators() {
        guard let make = symbol("MTActuatorCreateFromDeviceID"), let open = symbol("MTActuatorOpen") else { return }
        for id in knownIDs where id != 0 {
            guard let actuator = unsafeBitCast(make, to: CreateActuator.self)(id) else { continue }
            if unsafeBitCast(open, to: OpenActuator.self)(actuator) == 0 {
                actuators.append(actuator)
            } else {
                Unmanaged<CFTypeRef>.fromOpaque(actuator).release()
            }
        }
    }

    private func closeActuators() {
        if let close = symbol("MTActuatorClose") {
            for actuator in actuators { _ = unsafeBitCast(close, to: OpenActuator.self)(actuator) }
        }
        for actuator in actuators { Unmanaged<CFTypeRef>.fromOpaque(actuator).release() }
        actuators = []
    }

    /// Returns false when this trackpad cannot be reached, so the caller can use the standard way.
    func tick(_ pattern: Int32) -> Bool {
        guard !actuators.isEmpty, let act = symbol("MTActuatorActuate") else { return false }
        let play = unsafeBitCast(act, to: Actuate.self)
        var worked = false
        for actuator in actuators where play(actuator, pattern, 0, 0, 2) == 0 { worked = true }
        return worked
    }
}
