import AppKit
import ApplicationServices

private func tapCallback(
    _ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ info: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        Taps.shared.wakeAgain()
        return Unmanaged.passUnretained(event)
    }
    // Keys that Gimbal pressed itself.
    if event.getIntegerValueField(.eventSourceUserData) == Synth.mark {
        return Unmanaged.passUnretained(event)
    }
    guard let engine = Taps.shared.engine else { return Unmanaged.passUnretained(event) }
    if type == .flagsChanged {
        engine.flagsChanged(event.flags)
        return Unmanaged.passUnretained(event)
    }
    guard let result = engine.padEvent(type, event) else { return nil }
    return Unmanaged.passUnretained(result)
}

/// Two listeners. The first only hears modifier keys. The second hears the pointer and the keyboard,
/// and is switched off completely unless the pad is open.
final class Taps {
    static let shared = Taps()
    weak var engine: Engine?

    private var keyTap: CFMachPort?
    private var padTap: CFMachPort?
    private var padOpen = false

    var ready: Bool { keyTap != nil && padTap != nil }

    /// Needs the Accessibility permission. Returns false while that is missing.
    func install() -> Bool {
        if ready { return true }
        let keyMask = CGEventMask(1) << CGEventType.flagsChanged.rawValue
        let padTypes: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .keyDown]
        let padMask = padTypes.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        keyTap = make(keyMask)
        padTap = make(padMask)
        guard ready else {
            remove()
            return false
        }
        padIsOpen(false)
        return true
    }

    private func make(_ mask: CGEventMask) -> CFMachPort? {
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: tapCallback, userInfo: nil) else { return nil }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        return port
    }

    func remove() {
        for port in [keyTap, padTap] {
            if let port = port {
                CGEvent.tapEnable(tap: port, enable: false)
                CFMachPortInvalidate(port)
            }
        }
        keyTap = nil
        padTap = nil
    }

    func padIsOpen(_ open: Bool) {
        padOpen = open
        if let port = padTap, CGEvent.tapIsEnabled(tap: port) != open { CGEvent.tapEnable(tap: port, enable: open) }
    }

    /// Called when the permission was taken away while the app was running.
    var onLost: (() -> Void)?

    func wakeAgain() {
        // Never fight macOS over a listener it no longer allows: that could block the keyboard.
        guard AXIsProcessTrusted() else {
            engine?.close()
            remove()
            onLost?()
            return
        }
        // macOS also sends this message when Gimbal itself switches the pad's listener off. So this may only
        // ever switch on what should be on: switching off here would call itself again without end.
        for port in [keyTap, padOpen ? padTap : nil] {
            if let port = port, !CGEvent.tapIsEnabled(tap: port) { CGEvent.tapEnable(tap: port, enable: true) }
        }
    }
}
