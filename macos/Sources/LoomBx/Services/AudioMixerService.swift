import AudioToolbox
import CoreAudio
import Foundation
import LoomBxCore

/// Native CoreAudio device switcher, master volume & mute controller, and mic mute toggle.
@MainActor
final class AudioMixerService {
    func listDevices() -> (outputs: [AudioDeviceInfo], inputs: [AudioDeviceInfo]) {
        let defaultOut = defaultDeviceID(isOutput: true)
        let defaultIn = defaultDeviceID(isOutput: false)

        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr,
              size > 0 else { return ([], []) }

        let count = Int(size) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceIDs) == noErr else {
            return ([], [])
        }

        var outputs: [AudioDeviceInfo] = []
        var inputs: [AudioDeviceInfo] = []

        for id in deviceIDs {
            let name = deviceName(id) ?? "Audio Device \(id)"
            let rate = sampleRate(id)
            if hasStreams(id, scope: kAudioDevicePropertyScopeOutput) {
                outputs.append(AudioDeviceInfo(id: id, name: name, isOutput: true, isDefault: id == defaultOut, sampleRate: rate))
            }
            if hasStreams(id, scope: kAudioDevicePropertyScopeInput) {
                inputs.append(AudioDeviceInfo(id: id, name: name, isOutput: false, isDefault: id == defaultIn, sampleRate: rate))
            }
        }
        return (outputs, inputs)
    }

    func setDefaultDevice(_ deviceID: UInt32, isOutput: Bool) {
        var mutableID = AudioDeviceID(deviceID)
        var addr = AudioObjectPropertyAddress(
            mSelector: isOutput ? kAudioHardwarePropertyDefaultOutputDevice : kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            0,
            nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &mutableID
        )
    }

    func outputVolume() -> Float {
        let id = defaultDeviceID(isOutput: true)
        guard id != 0 else { return 0.5 }
        return readVolume(deviceID: id, scope: kAudioDevicePropertyScopeOutput)
    }

    func setOutputVolume(_ value: Float) {
        let id = defaultDeviceID(isOutput: true)
        guard id != 0 else { return }
        writeVolume(deviceID: id, scope: kAudioDevicePropertyScopeOutput, value: min(1, max(0, value)))
    }

    func isOutputMuted() -> Bool {
        let id = defaultDeviceID(isOutput: true)
        guard id != 0 else { return false }
        return readMute(deviceID: id, scope: kAudioDevicePropertyScopeOutput)
    }

    func setOutputMuted(_ muted: Bool) {
        let id = defaultDeviceID(isOutput: true)
        guard id != 0 else { return }
        writeMute(deviceID: id, scope: kAudioDevicePropertyScopeOutput, muted: muted)
    }

    func isMicMuted() -> Bool {
        let id = defaultDeviceID(isOutput: false)
        guard id != 0 else { return false }
        return readMute(deviceID: id, scope: kAudioDevicePropertyScopeInput)
    }

    func setMicMuted(_ muted: Bool) {
        let id = defaultDeviceID(isOutput: false)
        guard id != 0 else { return }
        writeMute(deviceID: id, scope: kAudioDevicePropertyScopeInput, muted: muted)
    }

    // MARK: - CoreAudio Low-Level Helpers

    private func defaultDeviceID(isOutput: Bool) -> AudioDeviceID {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: isOutput ? kAudioHardwarePropertyDefaultOutputDevice : kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return id
    }

    private func deviceName(_ id: AudioDeviceID) -> String? {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceNameCFString,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &name)
        guard status == noErr, let cf = name?.takeUnretainedValue() else { return nil }
        return cf as String
    }

    private func sampleRate(_ id: AudioDeviceID) -> Double {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var rate: Float64 = 48000
        var size = UInt32(MemoryLayout<Float64>.size)
        AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &rate)
        return rate
    }

    private func hasStreams(_ id: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr else { return false }
        return size > 0
    }

    private func readVolume(deviceID: AudioDeviceID, scope: AudioObjectPropertyScope) -> Float {
        for element in [kAudioObjectPropertyElementMain, UInt32(1)] {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: scope,
                mElement: element
            )
            if AudioObjectHasProperty(deviceID, &addr) {
                var vol: Float32 = 0.5
                var size = UInt32(MemoryLayout<Float32>.size)
                if AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &vol) == noErr {
                    return vol
                }
            }
        }
        return 0.5
    }

    private func writeVolume(deviceID: AudioDeviceID, scope: AudioObjectPropertyScope, value: Float) {
        var vol = Float32(value)
        for element in [kAudioObjectPropertyElementMain, UInt32(1)] {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: scope,
                mElement: element
            )
            if AudioObjectHasProperty(deviceID, &addr) {
                AudioObjectSetPropertyData(deviceID, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &vol)
                return
            }
        }
    }

    private func readMute(deviceID: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        for element in [kAudioObjectPropertyElementMain, UInt32(1)] {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: scope,
                mElement: element
            )
            if AudioObjectHasProperty(deviceID, &addr) {
                var muted: UInt32 = 0
                var size = UInt32(MemoryLayout<UInt32>.size)
                if AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &muted) == noErr {
                    return muted != 0
                }
            }
        }
        return false
    }

    private func writeMute(deviceID: AudioDeviceID, scope: AudioObjectPropertyScope, muted: Bool) {
        var val: UInt32 = muted ? 1 : 0
        for element in [kAudioObjectPropertyElementMain, UInt32(1)] {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: scope,
                mElement: element
            )
            if AudioObjectHasProperty(deviceID, &addr) {
                AudioObjectSetPropertyData(deviceID, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &val)
                return
            }
        }
    }
}
