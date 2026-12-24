import AudioToolbox
import CoreAudio
import Foundation

/// Listens for a new sound level, a new speaker, and a microphone in use.
final class SoundWatch {
    private var change: (() -> Void)?
    private var device = AudioObjectID(0)
    private var block: AudioObjectPropertyListenerBlock?

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func standard(input: Bool) -> AudioObjectID {
        var id = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var place = address(
            input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            kAudioObjectPropertyScopeGlobal)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &place, 0, nil, &size, &id)
        return id
    }

    func start(_ change: @escaping () -> Void) {
        self.change = change
        follow()
        var place = SoundWatch.address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &place, .main) { [weak self] _, _ in
            self?.follow()
            self?.change?()
        }
    }

    private func follow() {
        let selectors = [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute]
        if device != 0, let old = block {
            for selector in selectors {
                var place = SoundWatch.address(selector, kAudioDevicePropertyScopeOutput)
                AudioObjectRemovePropertyListenerBlock(device, &place, .main, old)
            }
        }
        device = SoundWatch.standard(input: false)
        guard device != 0 else { return }
        let new: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.change?() }
        block = new
        for selector in selectors {
            var place = SoundWatch.address(selector, kAudioDevicePropertyScopeOutput)
            AudioObjectAddPropertyListenerBlock(device, &place, .main, new)
        }
    }
}

/// Knows when any app uses the microphone.
final class MicWatch {
    private var device = AudioObjectID(0)

    func start(_ change: @escaping (Bool) -> Void) {
        device = SoundWatch.standard(input: true)
        guard device != 0 else { return }
        let id = device
        var place = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(id, &place, .main) { _, _ in
            var value = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            var where_ = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere, mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectGetPropertyData(id, &where_, 0, nil, &size, &value) == noErr else { return }
            change(value != 0)
        }
    }
}
