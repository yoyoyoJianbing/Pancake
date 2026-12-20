import Foundation
import SwiftData

@Model
final class TranslationRecord {
    @Attribute(.unique) var id: UUID
    var sourceText: String
    var translatedText: String
    var modeRaw: String
    var engineRaw: String
    var sourceLangRaw: String
    var targetLangRaw: String
    var phonetic: String?
    var dictionaryJSON: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        sourceText: String,
        translatedText: String,
        mode: QueryMode,
        engine: TranslationEngine,
        direction: LanguageDirection,
        dictionary: DictionaryEntry? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.modeRaw = mode.rawValue
        self.engineRaw = engine.rawValue
        self.sourceLangRaw = direction.source.rawValue
        self.targetLangRaw = direction.target.rawValue
        self.phonetic = dictionary?.phonetic
        if let dictionary, let data = try? JSONEncoder().encode(dictionary) {
            self.dictionaryJSON = String(data: data, encoding: .utf8)
        } else {
            self.dictionaryJSON = nil
        }
        self.createdAt = createdAt
    }

    var mode: QueryMode {
        QueryMode(rawValue: modeRaw) ?? .sentence
    }

    var engine: TranslationEngine {
        TranslationEngine(rawValue: engineRaw) ?? .google
    }

    var direction: LanguageDirection {
        LanguageDirection(
            source: TranslationLanguage(rawValue: sourceLangRaw) ?? .english,
            target: TranslationLanguage(rawValue: targetLangRaw) ?? .chinese
        )
    }

    var decodedDictionary: DictionaryEntry? {
        guard let dictionaryJSON, let data = dictionaryJSON.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(DictionaryEntry.self, from: data)
    }
}

@Model
final class VocabEntry {
    @Attribute(.unique) var id: UUID
    var word: String
    var normalizedWord: String
    var phonetic: String
    var meaningSummary: String
    var exampleSentence: String
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        word: String,
        phonetic: String = "",
        meaningSummary: String,
        exampleSentence: String = "",
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        self.normalizedWord = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.phonetic = phonetic
        self.meaningSummary = meaningSummary
        self.exampleSentence = exampleSentence
        self.note = note
        self.createdAt = createdAt
    }
}
