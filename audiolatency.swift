// Prints the default audio output as "<transport> <latency_ms> <name>"
// transport = airplay | bluetooth | builtin | hdmi | usb | other
import CoreAudio
import Foundation

func prop<T>(_ obj: AudioObjectID, _ sel: AudioObjectPropertySelector,
             _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, _ zero: T) -> T? {
    var addr = AudioObjectPropertyAddress(mSelector: sel, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    var v = zero
    var size = UInt32(MemoryLayout<T>.size)
    let err = withUnsafeMutableBytes(of: &v) { AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, $0.baseAddress!) }
    return err == noErr ? v : nil
}

let sys = AudioObjectID(kAudioObjectSystemObject)
guard let dev: AudioDeviceID = prop(sys, kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, 0) else {
    print("none 0 -"); exit(1)
}
let out = kAudioDevicePropertyScopeOutput
let transport: UInt32 = prop(dev, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal, 0) ?? 0
let rate: Float64 = prop(dev, kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, 0) ?? 44100
var frames = (prop(dev, kAudioDevicePropertyLatency, out, UInt32(0)) ?? 0)
          + (prop(dev, kAudioDevicePropertySafetyOffset, out, UInt32(0)) ?? 0)
          + (prop(dev, kAudioDevicePropertyBufferFrameSize, out, UInt32(0)) ?? 0)
// add the latency of the first output stream
var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: out, mElement: kAudioObjectPropertyElementMain)
var size: UInt32 = 0
if AudioObjectGetPropertyDataSize(dev, &addr, 0, nil, &size) == noErr, size > 0 {
    var streams = [AudioStreamID](repeating: 0, count: Int(size) / MemoryLayout<AudioStreamID>.size)
    AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &streams)
    frames += prop(streams[0], kAudioStreamPropertyLatency, kAudioObjectPropertyScopeGlobal, UInt32(0)) ?? 0
}
var name: CFString = "" as CFString
var naddr = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
var nsize = UInt32(MemoryLayout<CFString>.size)
_ = withUnsafeMutablePointer(to: &name) { AudioObjectGetPropertyData(dev, &naddr, 0, nil, &nsize, $0) }

let kind: String
switch transport {
case kAudioDeviceTransportTypeAirPlay: kind = "airplay"
case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: kind = "bluetooth"
case kAudioDeviceTransportTypeBuiltIn: kind = "builtin"
case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: kind = "hdmi"
case kAudioDeviceTransportTypeUSB: kind = "usb"
default: kind = "other"
}
print("\(kind) \(Int((Double(frames) / rate * 1000).rounded())) \(name)")
