import AppKit
import Carbon.HIToolbox

/// Keyboard shortcuts that work in every app. macOS itself listens for them, so this costs nothing.
final class HotKeys {
    static let shared = HotKeys()
    private var next: UInt32 = 1
    private var works: [UInt32: () -> Void] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var groups: [String: [UInt32]] = [:]
    private var listening = false

    /// Replaces the shortcuts of one part. Gives back the ones that another app already has.
    @discardableResult
    func set(_ group: String, _ list: [(keys: String, work: () -> Void)]) -> [String] {
        clear(group)
        listen()
        var taken: [String] = []
        var ids: [UInt32] = []
        for entry in list {
            guard let combo = KeyCombo(entry.keys) else { continue }
            var modifiers: UInt32 = 0
            if combo.flags.contains(.maskCommand) { modifiers |= UInt32(cmdKey) }
            if combo.flags.contains(.maskShift) { modifiers |= UInt32(shiftKey) }
            if combo.flags.contains(.maskAlternate) { modifiers |= UInt32(optionKey) }
            if combo.flags.contains(.maskControl) { modifiers |= UInt32(controlKey) }
            // A plain letter as a shortcut would take that letter away from every app.
            guard modifiers & ~UInt32(shiftKey) != 0 else { continue }
            let id = next
            next += 1
            var ref: EventHotKeyRef?
            let made = RegisterEventHotKey(
                UInt32(combo.code), modifiers, EventHotKeyID(signature: 0x474D_424C, id: id), GetApplicationEventTarget(), 0, &ref)
            guard made == noErr, let ref = ref else {
                taken.append(entry.keys)
                continue
            }
            refs[id] = ref
            works[id] = entry.work
            ids.append(id)
        }
        groups[group] = ids
        return taken
    }

    func clear(_ group: String) {
        for id in groups[group] ?? [] {
            if let ref = refs[id] { UnregisterEventHotKey(ref) }
            refs[id] = nil
            works[id] = nil
        }
        groups[group] = nil
    }

    private func listen() {
        guard !listening else { return }
        listening = true
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let read = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard read == noErr, let work = HotKeys.shared.works[id.id] else { return OSStatus(eventNotHandledErr) }
            work()
            return noErr
        }, 1, &kind, nil, nil)
    }
}
