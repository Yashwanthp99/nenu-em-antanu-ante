import CWhisper
import Foundation

public final class WhisperEngine: SpeechEngine, @unchecked Sendable {  // state is confined to `queue`
    public enum Failure: LocalizedError {
        case missingModel(String), failed
        public var errorDescription: String? {
            switch self {
            case .missingModel(let p): "Speech model could not be loaded: \(p)"
            case .failed: "Speech recognition failed"
            }
        }
    }
    let path: String
    let queue = DispatchQueue(label: "localflow.whisper", qos: .userInitiated)
    var ctx: OpaquePointer?
    var idle: DispatchWorkItem?
    public var idleSeconds = 300.0
    static let setUp: Void = {
        whisper_log_set({ _, _, _ in }, nil)
        ggml_backend_load_all()
    }()

    public init(modelPath: String) { path = modelPath }
    deinit { if let ctx { whisper_free(ctx) } }

    func load() throws -> OpaquePointer {
        if let ctx { return ctx }
        _ = Self.setUp
        var p = whisper_context_default_params()
        p.use_gpu = true
        p.flash_attn = true
        guard FileManager.default.fileExists(atPath: path), let c = whisper_init_from_file_with_params(path, p) else { throw Failure.missingModel(path) }
        ctx = c
        return c
    }

    func scheduleUnload() {
        idle?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.free() }
        idle = w
        queue.asyncAfter(deadline: .now() + idleSeconds, execute: w)
    }
    func free() { if let ctx { whisper_free(ctx) }; ctx = nil }

    public func preload() { queue.async { _ = try? self.load(); self.scheduleUnload() } }
    public func unload() { queue.async { self.free() } }
    public func shutDown() { queue.sync { self.idle?.cancel(); self.free() } }

    public func transcribe(_ samples: [Float], hint: String) async throws -> String {
        try await withCheckedThrowingContinuation { c in
            queue.async { c.resume(with: Result { defer { self.scheduleUnload() }; return try self.run(samples, hint) }) }
        }
    }

    func run(_ samples: [Float], _ hint: String) throws -> String {
        let ctx = try load()
        // Whisper needs at least a second of audio.
        let audio = samples + [Float](repeating: 0, count: max(0, 17600 - samples.count))
        var p = whisper_full_default_params(WHISPER_SAMPLING_BEAM_SEARCH)
        p.beam_search.beam_size = 5
        p.n_threads = 4
        p.no_context = true            // never carry over the previous dictation
        p.carry_initial_prompt = true  // keep the dictionary active in long recordings
        p.no_timestamps = audio.count < 28 * 16000  // timestamps keep words at 30 s window edges
        p.print_progress = false; p.print_realtime = false; p.print_timestamps = false; p.print_special = false
        let ok = "en".withCString { lang in
            hint.withCString { h in
                p.language = lang   // English mode keeps Hindi and Telugu words in English letters
                p.initial_prompt = hint.isEmpty ? nil : h
                return whisper_full(ctx, p, audio, Int32(audio.count))
            }
        }
        guard ok == 0 else { throw Failure.failed }
        return (0..<whisper_full_n_segments(ctx)).filter { whisper_full_get_segment_no_speech_prob(ctx, $0) < 0.8 }
            .compactMap { whisper_full_get_segment_text(ctx, $0).map { String(cString: $0) } }
            .joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
