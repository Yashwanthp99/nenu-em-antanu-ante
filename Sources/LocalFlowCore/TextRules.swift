import Foundation

/// Fast cleanup that needs no LLM.
public enum TextRules {
    static let repeatable: Set<String> = ["the", "a", "an", "i", "to", "we", "is", "and", "in", "of", "it", "my", "you", "for",
        "on", "but", "if", "this", "they", "he", "she", "are", "was", "can", "with", "at", "be", "our", "your"]
    static let numberWords: Set<String> = ["zero", "oh", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

    public static func apply(_ raw: String) -> String {
        var t = romanize(raw)
        t = sub(t, #"\[[A-Z_ ]+\]|\((?:music|silence|applause|laughs|coughs)\)"#, " ")
        // \u{1} marks a sentence that lost its opening filler and needs a new capital.
        t = sub(t, #"(?<=[.?!])\s+(?:(?:u+m+|u+h+|e+rm+|hmm+)\b[,.]*\s+)+"#, " \u{1}")
        t = sub(t, #"(?:^|(?<=[.?!])|,)?\s*\b(?:u+m+|u+h+|e+rm+|hmm+)\b[,.]*(?=\s|$|[?!])"#, " ")
        t = sub(t, #"\s+"#, " ").trimmingCharacters(in: .whitespacesAndNewlines)
        t = removeRepeats(t)
        t = sub(t, #"\s+([,.?!])"#, "$1")
        t = sub(t, #"^[,.\s]+"#, "")
        while let mark = t.firstIndex(of: "\u{1}") {
            t.remove(at: mark)
            if mark < t.endIndex { t.replaceSubrange(mark...mark, with: t[mark].uppercased()) }
        }
        return capitalizeSentences(t)
    }

    static func sub(_ s: String, _ pattern: String, _ with: String) -> String {
        s.replacingOccurrences(of: pattern, with: with, options: [.regularExpression, .caseInsensitive])
    }

    public static func normalized(_ word: some StringProtocol) -> String {
        word.lowercased().trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    }

    static func removeRepeats(_ text: String) -> String {
        var words = text.split(separator: " ").map(String.init)
        for size in stride(from: 4, through: 1, by: -1) {
            var i = 0
            while i + 2 * size <= words.count {
                let a = words[i..<i + size], b = words[i + size..<i + 2 * size]
                let na = a.map { normalized($0) }
                let endsSentence = a.contains { ".?!".contains($0.last!) }
                let hasNumber = na.contains { numberWords.contains($0) || $0.contains(where: \.isNumber) }
                // Doubled single words are often deliberate ("very very", "dheere dheere"), so only drop small English ones.
                let safe = size > 1 ? Set(na).count > 1 : repeatable.contains(na[0])
                if na == b.map({ normalized($0) }), !na.contains(""), !endsSentence, !hasNumber, safe {
                    let first = words[i]
                    words.removeSubrange(i..<i + size)
                    if first.first!.isUppercase { words[i] = words[i].prefix(1).uppercased() + words[i].dropFirst() }
                } else { i += 1 }
            }
        }
        return words.joined(separator: " ")
    }

    static func capitalizeSentences(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    static func isDevanagari(_ s: Unicode.Scalar) -> Bool { (0x0900...0x097F).contains(s.value) }
    static func isTelugu(_ s: Unicode.Scalar) -> Bool { (0x0C00...0x0C7F).contains(s.value) }

    /// Spells any Hindi or Telugu script in English letters.
    public static func romanize(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: { isDevanagari($0) || isTelugu($0) }) else { return text }
        var out = "", run = ""
        func flush() {
            guard !run.isEmpty else { return }
            var latin = run.applyingTransform(.toLatin, reverse: false) ?? run
            latin = latin.replacingOccurrences(of: "ṁ", with: "n").replacingOccurrences(of: "ṃ", with: "n")
            latin = latin.applyingTransform(.stripCombiningMarks, reverse: false) ?? latin
            // Hindi drops the final "a" that transliteration adds: एक is "ek", not "eka".
            if let last = run.unicodeScalars.last, (0x0915...0x0939).contains(last.value), run.unicodeScalars.count > 1, latin.hasSuffix("a") {
                latin.removeLast()
            }
            out += latin; run = ""
        }
        for ch in text {
            if ch == "।" { flush(); out += "." }
            else if ch.unicodeScalars.contains(where: { isDevanagari($0) || isTelugu($0) }) { run.append(ch) }
            else { flush(); out.append(ch) }
        }
        flush()
        return out
    }

    /// One line, so dictation can never press Return in a terminal.
    public static func singleLine(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { CharacterSet.controlCharacters.union(.newlines).contains($0) ? " " : $0 }))
            .replacingOccurrences(of: " {2,}", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }
}
