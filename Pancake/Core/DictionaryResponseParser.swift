import Foundation

// Sanitizes local LLM outputs (strips reasoning tags) and parses structured dictionary responses.
enum DictionaryResponseParser {
    private struct RawDictionaryPayload: Decodable {
        let phonetic: String?
        let summary: String?
        let meanings: [RawMeaning]?
        let examples: [RawExample]?
    }

    private struct RawMeaning: Decodable {
        let pos: String?
        let definitions: [String]?
    }

    private struct RawExample: Decodable {
        let en: String?
        let zh: String?
    }

    static func stripReasoningTags(from text: String) -> String {
        var result = text
        // Remove completed <think>...</think> blocks emitted by reasoning models such as Qwen3
        while let start = result.range(of: "<think>"),
              let end = result.range(of: "</think>", range: start.upperBound..<result.endIndex) {
            result.removeSubrange(start.lowerBound..<end.upperBound)
        }
        // Hide an in-progress unclosed <think> block during streaming
        if let openStart = result.range(of: "<think>") {
            result.removeSubrange(openStart.lowerBound..<result.endIndex)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func parseDictionary(word: String, rawOutput: String) -> DictionaryEntry? {
        let cleaned = stripReasoningTags(from: rawOutput)
        guard let jsonString = extractJSONObject(from: cleaned),
              let data = jsonString.data(using: .utf8),
              let payload = try? JSONDecoder().decode(RawDictionaryPayload.self, from: data) else {
            return nil
        }

        let meanings: [DictionaryMeaning] = (payload.meanings ?? []).compactMap { item in
            let defs = (item.definitions ?? [])
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard !defs.isEmpty else { return nil }
            return DictionaryMeaning(
                partOfSpeech: (item.pos ?? "释义").trimmingCharacters(in: .whitespacesAndNewlines),
                definitions: defs
            )
        }

        let examples: [DictionaryExample] = (payload.examples ?? []).compactMap { item in
            let en = (item.en ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let zh = (item.zh ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !en.isEmpty || !zh.isEmpty else { return nil }
            return DictionaryExample(english: en, chinese: zh)
        }

        let summary = (payload.summary ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackSummary = meanings.first?.definitions.first ?? cleaned
        guard !meanings.isEmpty || !summary.isEmpty else { return nil }

        return DictionaryEntry(
            word: word,
            phonetic: payload.phonetic?.trimmingCharacters(in: .whitespacesAndNewlines),
            meanings: meanings.isEmpty
                ? [DictionaryMeaning(partOfSpeech: "释义", definitions: [fallbackSummary])]
                : meanings,
            examples: examples,
            summary: summary.isEmpty ? fallbackSummary : summary
        )
    }

    private static func extractJSONObject(from text: String) -> String? {
        guard let firstBrace = text.firstIndex(of: "{"),
              let lastBrace = text.lastIndex(of: "}"),
              firstBrace < lastBrace else {
            return nil
        }
        return String(text[firstBrace...lastBrace])
    }
}
