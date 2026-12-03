import AudioToolbox
import CoreAudio

/// 讀寫預設輸出裝置的主音量。
enum SystemVolume {
    /// 0...1；裝置不支援音量控制時回傳 nil。
    static var volume: Float? {
        guard let deviceID = defaultOutputDeviceID else { return nil }
        var address = volumeAddress
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
        return status == noErr ? volume : nil
    }

    static func setVolume(_ volume: Float) {
        guard let deviceID = defaultOutputDeviceID else { return }
        var address = volumeAddress
        var clampedVolume = Float32(min(max(volume, 0), 1))
        AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &clampedVolume)

        // 跟音量鍵一樣：調到 0 就靜音，往上調就解除靜音。
        setMuted(clampedVolume == 0)
    }

    /// 裝置不支援靜音時回傳 nil。
    static var isMuted: Bool? {
        guard let deviceID = defaultOutputDeviceID else { return nil }
        var address = muteAddress
        guard AudioObjectHasProperty(deviceID, &address) else { return nil }
        var isMuted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &isMuted)
        return status == noErr ? isMuted != 0 : nil
    }

    static func setMuted(_ isMuted: Bool) {
        guard let deviceID = defaultOutputDeviceID else { return }
        var address = muteAddress
        guard AudioObjectHasProperty(deviceID, &address) else { return }
        var value: UInt32 = isMuted ? 1 : 0
        AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
    }

    private static var muteAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static var volumeAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static var defaultOutputDeviceID: AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID
        )
        return status == noErr && deviceID != 0 ? deviceID : nil
    }
}
