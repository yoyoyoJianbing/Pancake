import Foundation

// Calls Google Translate public endpoints with cookie-less sessions and automatic multi-endpoint fallback.
final class GoogleTranslationProvider: TranslationProvider, @unchecked Sendable {
    let engine: TranslationEngine = .google
    private let session: URLSession

    private enum EndpointStrategy: CaseIterable {
        case gtxSingle
        case chromeDictSingle
        case clients5Compact
    }

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            // Ephemeral cookie-less session avoids sticky rate-limit cookies on shared IPs
            let config = URLSessionConfiguration.ephemeral
            config.httpShouldSetCookies = false
            config.httpCookieAcceptPolicy = .never
            config.timeoutIntervalForRequest = 10
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
    }

    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let result = try await self.performWithFallback(request)
                    continuation.yield(.completed(
                        translatedText: result.translatedText,
                        dictionary: result.dictionary
                    ))
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func performWithFallback(
        _ request: TranslationRequest
    ) async throws -> (translatedText: String, dictionary: DictionaryEntry?) {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TranslationError.emptyInput }

        var lastError: Error = TranslationError.invalidResponse
        for strategy in EndpointStrategy.allCases {
            try Task.checkCancellation()
            do {
                return try await execute(strategy: strategy, text: trimmed, request: request)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func execute(
        strategy: EndpointStrategy,
        text: String,
        request: TranslationRequest
    ) async throws -> (translatedText: String, dictionary: DictionaryEntry?) {
        let url = try buildURL(for: strategy, text: text, direction: request.direction, mode: request.mode)
        var urlRequest = URLRequest(url: url, timeoutInterval: 10)
        urlRequest.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
            forHTTPHeaderField: "User-Agent"
        )
        urlRequest.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw TranslationError.networkFailure(error.localizedDescription)
        }

        if let httpResponse = response as? HTTPURLResponse {
            if httpResponse.statusCode == 429 {
                throw TranslationError.rateLimited
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                throw TranslationError.networkFailure("HTTP \(httpResponse.statusCode)")
            }
        }

        switch strategy {
        case .gtxSingle, .chromeDictSingle:
            return try parseSingleResponse(data: data, originalText: text, mode: request.mode)
        case .clients5Compact:
            return try parseCompactResponse(data: data, originalText: text, mode: request.mode)
        }
    }

    private func buildURL(
        for strategy: EndpointStrategy,
        text: String,
        direction: LanguageDirection,
        mode: QueryMode
    ) throws -> URL {
        switch strategy {
        case .gtxSingle, .chromeDictSingle:
            var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")
            let clientName = strategy == .gtxSingle ? "gtx" : "dict-chrome-ex"
            var queryItems: [URLQueryItem] = [
                URLQueryItem(name: "client", value: clientName),
                URLQueryItem(name: "sl", value: direction.source.googleCode),
                URLQueryItem(name: "tl", value: direction.target.googleCode),
                URLQueryItem(name: "dt", value: "t"),
                URLQueryItem(name: "q", value: text)
            ]
            if mode == .word {
                queryItems.append(contentsOf: [
                    URLQueryItem(name: "dt", value: "bd"),
                    URLQueryItem(name: "dt", value: "rm"),
                    URLQueryItem(name: "dt", value: "ex")
                ])
            }
            components?.queryItems = queryItems
            guard let url = components?.url else { throw TranslationError.invalidURL }
            return url

        case .clients5Compact:
            var components = URLComponents(string: "https://clients5.google.com/translate_a/t")
            components?.queryItems = [
                URLQueryItem(name: "client", value: "dict-chrome-ex"),
                URLQueryItem(name: "sl", value: direction.source.googleCode),
                URLQueryItem(name: "tl", value: direction.target.googleCode),
                URLQueryItem(name: "q", value: text)
            ]
            guard let url = components?.url else { throw TranslationError.invalidURL }
            return url
        }
    }

    private func parseSingleResponse(
        data: Data,
        originalText: String,
        mode: QueryMode
    ) throws -> (translatedText: String, dictionary: DictionaryEntry?) {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [Any] else {
            throw TranslationError.invalidResponse
        }

        let translatedText = extractTranslatedText(from: root)
        guard !translatedText.isEmpty else {
            throw TranslationError.invalidResponse
        }

        guard mode == .word else {
            return (translatedText, nil)
        }

        let phonetic = extractPhonetic(from: root)
        let meanings = extractMeanings(from: root)
        let examples = extractExamples(from: root)

        let dictionary = DictionaryEntry(
            word: originalText,
            phonetic: phonetic,
            meanings: meanings.isEmpty
                ? [DictionaryMeaning(partOfSpeech: "释义", definitions: [translatedText])]
                : meanings,
            examples: examples,
            summary: translatedText
        )
        return (translatedText, dictionary)
    }

    private func parseCompactResponse(
        data: Data,
        originalText: String,
        mode: QueryMode
    ) throws -> (translatedText: String, dictionary: DictionaryEntry?) {
        let json = try JSONSerialization.jsonObject(with: data)
        var translated = ""

        if let strings = json as? [String], let first = strings.first {
            translated = first
        } else if let nested = json as? [[Any]], let firstPair = nested.first, let first = firstPair.first as? String {
            translated = first
        } else if let single = json as? String {
            translated = single
        }

        translated = translated.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !translated.isEmpty else { throw TranslationError.invalidResponse }

        guard mode == .word else {
            return (translated, nil)
        }

        let dictionary = DictionaryEntry(
            word: originalText,
            phonetic: nil,
            meanings: [DictionaryMeaning(partOfSpeech: "释义", definitions: [translated])],
            examples: [],
            summary: translated
        )
        return (translated, dictionary)
    }

    private func extractTranslatedText(from root: [Any]) -> String {
        guard let sentenceBlocks = root.first as? [Any] else { return "" }
        let parts = sentenceBlocks.compactMap { block -> String? in
            guard let items = block as? [Any], let segment = items.first as? String else {
                return nil
            }
            return segment
        }
        return parts.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func extractPhonetic(from root: [Any]) -> String? {
        guard let sentenceBlocks = root.first as? [Any] else { return nil }
        for block in sentenceBlocks {
            guard let items = block as? [Any] else { continue }
            for idx in [3, 2] where items.indices.contains(idx) {
                if let candidate = items[idx] as? String, !candidate.isEmpty {
                    return candidate
                }
            }
        }
        return nil
    }

    private func extractMeanings(from root: [Any]) -> [DictionaryMeaning] {
        guard root.count > 1, let dictBlocks = root[1] as? [Any] else { return [] }
        return dictBlocks.compactMap { block -> DictionaryMeaning? in
            guard let items = block as? [Any],
                  let pos = items.first as? String,
                  items.count > 1,
                  let terms = items[1] as? [String],
                  !terms.isEmpty else {
                return nil
            }
            return DictionaryMeaning(
                partOfSpeech: Self.abbreviatePOS(pos),
                definitions: Array(terms.prefix(6))
            )
        }
    }

    private func extractExamples(from root: [Any]) -> [DictionaryExample] {
        guard root.count > 13,
              let container = root[13] as? [Any],
              let list = container.first as? [Any] else {
            return []
        }

        return list.prefix(3).compactMap { entry -> DictionaryExample? in
            guard let fields = entry as? [Any],
                  let rawSentence = fields.first as? String else {
                return nil
            }
            let cleaned = rawSentence
                .replacingOccurrences(of: "<b>", with: "")
                .replacingOccurrences(of: "</b>", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return nil }
            return DictionaryExample(english: cleaned, chinese: "")
        }
    }

    private static func abbreviatePOS(_ raw: String) -> String {
        switch raw.lowercased() {
        case "noun": "n."
        case "verb": "v."
        case "adjective": "adj."
        case "adverb": "adv."
        case "preposition": "prep."
        case "conjunction": "conj."
        case "pronoun": "pron."
        case "interjection": "interj."
        default: raw
        }
    }
}
