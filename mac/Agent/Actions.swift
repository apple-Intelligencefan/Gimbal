import AppKit
import ApplicationServices
import AudioToolbox
import CoreAudio

/// Presses keys for the user. Every event is marked, so the app never reacts to itself.
enum Synth {
    static let mark: Int64 = 0x47_4D_42_4C

    static func post(_ code: UInt16, down: Bool, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .privateState)
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: mark)
        event.post(tap: .cghidEventTap)
    }

    static func press(_ text: String) {
        guard let combo = KeyCombo(text) else { return }
        post(combo.code, down: true, flags: combo.flags)
        post(combo.code, down: false, flags: combo.flags)
    }

    /// Media and brightness keys from the top row of the keyboard.
    static func special(_ key: Int) {
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                data1: (key << 16) | (state << 8), data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    static func type(_ text: String) {
        let units = Array(text.utf16)
        let source = CGEventSource(stateID: .privateState)
        var start = 0
        while start < units.count {
            var end = min(start + 16, units.count)
            // Never cut an emoji in half.
            if end < units.count && UTF16.isTrailSurrogate(units[end]) { end -= 1 }
            let part = Array(units[start..<end])
            for down in [true, false] {
                guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
                event.flags = []
                event.keyboardSetUnicodeString(stringLength: part.count, unicodeString: part)
                event.setIntegerValueField(.eventSourceUserData, value: mark)
                event.post(tap: .cghidEventTap)
            }
            start = end
        }
    }

    static func scroll(_ pixels: Int32) {
        guard let event = CGEvent(
            scrollWheelEvent2Source: CGEventSource(stateID: .privateState), units: .pixel,
            wheelCount: 1, wheel1: pixels, wheel2: 0, wheel3: 0) else { return }
        event.flags = []
        event.setIntegerValueField(.eventSourceUserData, value: mark)
        event.post(tap: .cghidEventTap)
    }
}

/// Reads and sets the sound level directly, without the system's own overlay.
enum Sound {
    private static func device() -> AudioObjectID? {
        var id = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let result = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id)
        return result == noErr && id != 0 ? id : nil
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    static var level: Double? {
        guard let id = device() else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        var where_ = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        guard AudioObjectHasProperty(id, &where_),
              AudioObjectGetPropertyData(id, &where_, 0, nil, &size, &value) == noErr else { return nil }
        return muted ? 0 : Double(value)
    }

    static func set(_ level: Double) {
        guard let id = device() else { return }
        var value = Float32(min(1, max(0, level)))
        var where_ = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        AudioObjectSetPropertyData(id, &where_, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
        if muted && level > 0 { muted = false }
    }

    static var muted: Bool {
        get {
            guard let id = device() else { return false }
            var value = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            var where_ = address(kAudioDevicePropertyMute)
            guard AudioObjectHasProperty(id, &where_),
                  AudioObjectGetPropertyData(id, &where_, 0, nil, &size, &value) == noErr else { return false }
            return value != 0
        }
        set {
            guard let id = device() else { return }
            var value: UInt32 = newValue ? 1 : 0
            var where_ = address(kAudioDevicePropertyMute)
            guard AudioObjectHasProperty(id, &where_) else { return }
            AudioObjectSetPropertyData(id, &where_, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
        }
    }
}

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

/// Moves the front window. Uses the same Accessibility permission as the rest of the app.
enum Windows {
    enum Place { case left, right, fill, center }

    static func move(_ place: Place) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var found: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &found) == .success,
              let raw = found, CFGetTypeID(raw) == AXUIElementGetTypeID() else { return }
        let window = raw as! AXUIElement
        guard let first = NSScreen.screens.first, let now = frame(of: window) else { return }

        // Accessibility counts from the top left of the first screen, AppKit from the bottom left.
        let middle = CGPoint(x: now.midX, y: first.frame.maxY - now.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(middle) } ?? first
        let area = screen.visibleFrame
        let top = first.frame.maxY - area.maxY
        var target = CGRect(x: area.minX, y: top, width: area.width, height: area.height)
        switch place {
        case .left: target.size.width = (area.width / 2).rounded()
        case .right:
            target.size.width = (area.width / 2).rounded()
            target.origin.x = area.maxX - target.width
        case .fill: break
        case .center:
            target = CGRect(
                x: area.midX - now.width / 2, y: top + (area.height - now.height) / 2,
                width: now.width, height: now.height)
        }
        // Position, size, position: some apps clamp the size to where the window was.
        set(window, target.origin)
        set(window, target.size)
        set(window, target.origin)
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        var position: CFTypeRef?, size: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &size) == .success,
              let p = position, let s = size,
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, extent = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &point)
        AXValueGetValue(s as! AXValue, .cgSize, &extent)
        return CGRect(origin: point, size: extent)
    }

    private static func set(_ window: AXUIElement, _ origin: CGPoint) {
        var value = origin
        guard let ax = AXValueCreate(.cgPoint, &value) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, ax)
    }

    private static func set(_ window: AXUIElement, _ size: CGSize) {
        var value = size
        guard let ax = AXValueCreate(.cgSize, &value) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, ax)
    }
}

enum Actions {
    private typealias DockMessage = @convention(c) (CFString, Int32) -> Int32

    static func run(_ action: PadAction) {
        if let combo = action.kind.combo {
            Synth.press(combo)
            return
        }
        if let seconds = action.kind.seconds {
            Media.skip(seconds)
            return
        }
        switch action.kind {
        case .playPause: Synth.special(16)
        case .nextTrack: Synth.special(17)
        case .previousTrack: Synth.special(18)
        case .mute: Sound.muted.toggle()
        case .volumeUp: Synth.special(0)
        case .volumeDown: Synth.special(1)
        case .brightnessUp: Synth.special(2)
        case .brightnessDown: Synth.special(3)
        case .sleepDisplay: launch("/usr/bin/pmset", ["displaysleepnow"])
        case .missionControl: expose("com.apple.expose.awake", spare: [])
        case .appWindows: expose("com.apple.expose.front.awake", spare: ["2"])
        case .showDesktop: expose("com.apple.showdesktop.awake", spare: ["1"])
        case .lastApp: switchBack()
        case .snapLeft: Windows.move(.left)
        case .snapRight: Windows.move(.right)
        case .snapFill: Windows.move(.fill)
        case .snapCenter: Windows.move(.center)
        case .keystroke: Synth.press(action.value)
        case .typeText: Synth.type(action.value)
        case .open: open(action.value)
        case .shortcut:
            if !action.value.isEmpty { launch("/usr/bin/shortcuts", ["run", action.value]) }
        default: break
        }
    }

    private static func switchBack() {
        AppSwitcher.begin()
        AppSwitcher.step(forward: true)
        AppSwitcher.end()
    }

    private static func open(_ value: String) {
        guard !value.isEmpty else { return }
        if value.contains("://") || value.hasPrefix("mailto:") {
            if let url = URL(string: value) { NSWorkspace.shared.open(url) }
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: (value as NSString).expandingTildeInPath))
    }

    /// Asks the Dock directly. Opens Apple's Mission Control app when that no longer works.
    private static func expose(_ message: String, spare: [String]) {
        if let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockSendNotification") {
            _ = unsafeBitCast(symbol, to: DockMessage.self)(message as CFString, 0)
            return
        }
        launch("/System/Applications/Mission Control.app/Contents/MacOS/Mission Control", spare)
    }

    private static func launch(_ path: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { NSLog("Gimbal could not start \(path): \(error.localizedDescription)") }
    }
}

/// Holds ⌘ down while the finger moves through the app switcher.
enum AppSwitcher {
    private static var open = false

    static func begin() {
        guard !open else { return }
        open = true
        Synth.post(55, down: true, flags: .maskCommand)
    }

    static func step(forward: Bool) {
        let flags: CGEventFlags = forward ? .maskCommand : [.maskCommand, .maskShift]
        Synth.post(48, down: true, flags: flags)
        Synth.post(48, down: false, flags: flags)
    }

    static func end() {
        guard open else { return }
        open = false
        Synth.post(55, down: false, flags: [])
    }
}
