import AVFoundation
import CoreAudio

/// Records 16 kHz mono into memory. Audio is never written to disk.
final class AudioRecorder {
    struct Device { let id: AudioDeviceID, uid: String, name: String }
    var onLevel: (Float) -> Void = { _ in }
    var onFailure: (String) -> Void = { _ in }
    private let queue = DispatchQueue(label: "localflow.audio", qos: .userInteractive)
    private let lock = NSLock()
    private var samples: [Float] = []
    private var engine: AVAudioEngine?
    private var observer: NSObjectProtocol?

    func start(microphone: String?) {
        queue.async {
            self.lock.withLock { self.samples = [] }
            self.startEngine(microphone)
        }
    }

    func stop(_ done: @escaping ([Float]) -> Void) {
        queue.async {
            // Lets the last buffer arrive so the final word isn't clipped.
            if self.engine != nil { Thread.sleep(forTimeInterval: 0.12) }
            self.stopEngine()
            let result = self.lock.withLock { defer { self.samples = [] }; return self.samples }
            DispatchQueue.main.async { done(result) }
        }
    }

    private func startEngine(_ microphone: String?) {
        stopEngine()
        let engine = AVAudioEngine(), input = engine.inputNode
        if let microphone, var id = Self.devices().first(where: { $0.uid == microphone })?.id, let unit = input.audioUnit {
            AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &id, UInt32(MemoryLayout<AudioDeviceID>.size))
        }
        let format = input.outputFormat(forBus: 0)
        let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
        guard format.sampleRate > 0, let converter = AVAudioConverter(from: format, to: target) else { return fail("No microphone found") }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * 16000 / format.sampleRate) + 32
            guard let self, let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var used = false
            converter.convert(to: out, error: nil) { _, status in
                status.pointee = used ? .noDataNow : .haveData
                defer { used = true }
                return used ? nil : buffer
            }
            let new = Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength)))
            self.lock.withLock { self.samples += new }
            let rms = (new.reduce(0) { $0 + $1 * $1 } / Float(max(new.count, 1))).squareRoot()
            DispatchQueue.main.async { self.onLevel(rms) }
        }
        // For example, headphones connected mid-recording: carry on with what was already captured.
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self, weak engine] _ in
            self?.queue.async { if let self, let engine, self.engine === engine, !engine.isRunning { self.startEngine(microphone) } }
        }
        self.engine = engine
        do { try engine.start() } catch { stopEngine(); fail("Microphone could not start") }
    }

    private func fail(_ message: String) { DispatchQueue.main.async { self.onFailure(message) } }

    private func stopEngine() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    static func devices() -> [Device] {
        func address(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
            .init(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        }
        func string(_ id: AudioDeviceID, _ s: AudioObjectPropertySelector) -> String? {
            var a = address(s), value: Unmanaged<CFString>?, size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr ? value?.takeRetainedValue() as String? : nil
        }
        let system = AudioObjectID(kAudioObjectSystemObject)
        var a = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput), n: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &n) == noErr, n > 0,
                  let uid = string(id, kAudioDevicePropertyDeviceUID), let name = string(id, kAudioObjectPropertyName),
                  !uid.hasPrefix("CADefaultDevice") else { return nil }
            return Device(id: id, uid: uid, name: name)
        }
    }
}
