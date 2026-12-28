/// Swap in another recognizer by conforming to this.
public protocol SpeechEngine: AnyObject {
    func preload()
    /// 16 kHz mono samples in, text out.
    func transcribe(_ samples: [Float], hint: String) async throws -> String
    func unload()
    /// Frees the model before the process exits. The Metal backend aborts otherwise.
    func shutDown()
}

public enum SpeechDetector {
    /// True if the clip has enough sound to be speech. Whisper invents text when given silence.
    public static func hasSpeech(_ samples: [Float]) -> Bool {
        let frame = 480
        guard samples.count >= frame * 10 else { return false }
        var loud = 0
        for start in stride(from: 0, to: samples.count - frame + 1, by: frame) {
            var sum: Float = 0
            for i in start..<start + frame { sum += samples[i] * samples[i] }
            if (sum / Float(frame)).squareRoot() > 0.004 { loud += 1 }
        }
        return loud >= 5
    }
}
