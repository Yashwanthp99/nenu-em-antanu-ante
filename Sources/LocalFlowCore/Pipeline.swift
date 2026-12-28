import Foundation

public struct Dictation { public var heard = "", typed = "", usedLLM = false, speechSeconds = 0.0, cleanupSeconds = 0.0 }

public enum Pipeline {
    public static func run(_ samples: [Float], engine: SpeechEngine, cleaner: TextCleaner?, hint: String) async throws -> Dictation {
        var d = Dictation()
        guard SpeechDetector.hasSpeech(samples) else { return d }
        var t = Date()
        d.heard = try await engine.transcribe(samples, hint: hint)
        d.speechSeconds = Date().timeIntervalSince(t); t = Date()
        d.typed = TextRules.singleLine(TextRules.apply(d.heard))
        if let cleaner, !d.typed.isEmpty { (d.typed, d.usedLLM) = await cleaner.clean(d.typed) }
        d.cleanupSeconds = Date().timeIntervalSince(t)
        return d
    }
}
