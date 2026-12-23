import Foundation
import NaturalLanguage

// Classifies query text into word/phrase vs sentence and resolves English <-> Chinese direction.
enum InputClassifier {
    static func classifyMode(for rawText: String) -> QueryMode {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("\n") else { return .sentence }

        // Chinese queries should always produce natural translations rather than phonetic dictionary cards
        if containsChinese(trimmed) {
            return .sentence
        }

        let sentencePunctuation = CharacterSet(charactersIn: ".?!;:,。？！；：，")
        if trimmed.rangeOfCharacter(from: sentencePunctuation) != nil {
            return .sentence
        }

        let words = trimmed.split(whereSeparator: \.isWhitespace)
        // Single English word or short 1-3 word phrasal verb / idiom
        return words.count <= 3 && trimmed.count <= 36 ? .word : .sentence
    }

    // Detects concise Chinese words/idioms (1-4 CJK characters, no punctuation) suitable for rich ZH -> EN cards.
    static func isShortChineseWord(_ rawText: String) -> Bool {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 4 else { return false }
        return trimmed.unicodeScalars.allSatisfy { scalar in
            (0x4E00...0x9FFF).contains(scalar.value)
                || (0x3400...0x4DBF).contains(scalar.value)
        }
    }

    static func resolveDirection(
        for rawText: String,
        override: LanguageDirection? = nil
    ) -> LanguageDirection {
        if let override, override.source != .auto, override.target != .auto {
            return override
        }
        return containsChinese(rawText) ? .chineseToEnglish : .englishToChinese
    }

    static func containsChinese(_ text: String) -> Bool {
        let chineseCount = text.unicodeScalars.reduce(into: 0) { count, scalar in
            if (0x4E00...0x9FFF).contains(scalar.value)
                || (0x3400...0x4DBF).contains(scalar.value) {
                count += 1
            }
        }
        if chineseCount > 0 {
            return true
        }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        return recognizer.dominantLanguage == .simplifiedChinese
            || recognizer.dominantLanguage == .traditionalChinese
    }
}
