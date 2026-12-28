import Foundation

public enum Settings {
    static let d = UserDefaults.standard
    /// Off by default: on 8 GB of RAM the LLM added 1-5 s per dictation without improving the test recordings.
    public static var cleanup: Bool { get { d.bool(forKey: "cleanup") } set { d.set(newValue, forKey: "cleanup") } }
    /// Core Audio device UID; nil means the system default.
    public static var microphone: String? { get { d.string(forKey: "microphone") } set { d.set(newValue, forKey: "microphone") } }
    public static let models = [("Accurate", "ggml-large-v3-q5_0.bin"), ("Faster", "ggml-large-v3-turbo-q5_0.bin")]
    public static var model: String { get { d.string(forKey: "model") ?? models[0].1 } set { d.set(newValue, forKey: "model") } }
    public static var modelPath: String { NSHomeDirectory() + "/LocalFlow/models/" + model }

    public static let dictionaryURL = URL.applicationSupportDirectory.appending(path: "LocalFlow/dictionary.txt")
    static let defaultDictionary = """
    # Words LocalFlow should expect. Write names, technical terms and Hindi or Telugu words the way you want them typed.
    # Short natural phrases work best. Keep it under about 100 words. Lines starting with # are ignored.
    Arre yaar, accha, theek hai. Thoda time lagega, ek baar check karo, aur koi baat nahi.
    Nenu repu vastanu, nuvvu cheppu, konchem late ga, chala bagundi, sare, enti, ela unnav.
    GitHub, FastAPI, Postgres.

    """
    public static func createDictionaryIfNeeded() {
        guard !FileManager.default.fileExists(atPath: dictionaryURL.path) else { return }
        try? FileManager.default.createDirectory(at: dictionaryURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? defaultDictionary.write(to: dictionaryURL, atomically: true, encoding: .utf8)
    }
    public static var hint: String { parse((try? String(contentsOf: dictionaryURL, encoding: .utf8)) ?? defaultDictionary) }
    static func parse(_ s: String) -> String {
        s.split(separator: "\n").filter { !$0.hasPrefix("#") }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }
}
