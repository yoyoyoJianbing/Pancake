import Foundation

// Lightweight authoritative dictionary service returning US/UK IPA, inflections, phrases, exam tags, and examples.
actor DictionaryLookupService {
    private static let enDictsParam = #"{"count":3,"dicts":[["ec","phrs","blng_sents_part"]]}"#
    private static let zhDictsParam = #"{"count":2,"dicts":[["ce","blng_sents_part"]]}"#
    private static let posPattern = try! NSRegularExpression(
        pattern: #"^([a-zA-Z]{1,6}\.(?:\s*/\s*[a-zA-Z]{1,6}\.)?)\s+"#
    )
    private static let tagPriority: [String: Int] = [
        "CET4": 1, "CET6": 2, "考研": 3, "IELTS": 4, "TOEFL": 5,
        "GRE": 6, "SAT": 7, "GMAT": 8, "商务英语": 9, "高中": 10, "初中": 11
    ]

    private let session: URLSession
    private var cache: [String: DictionaryEntry] = [:]
    private var cacheOrder: [String] = []
    private let maxCacheEntries = 140

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2.5
        config.timeoutIntervalForResource = 3.2
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        self.session = URLSession(configuration: config)
    }

    // Returns a rich authoritative dictionary card for English words/phrases, or nil to fall back.
    func lookupWord(_ rawQuery: String) async -> DictionaryEntry? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 36 else { return nil }

        let key = "en:\(trimmed.lowercased())"
        if let cached = cache[key] {
            return cached
        }

        guard let root = await fetchJSON(query: trimmed, dictsParam: Self.enDictsParam),
              let entry = Self.parseEnglishEntry(from: root, fallbackWord: trimmed) else {
            return nil
        }

        storeInCache(entry, forKey: key)
        return entry
    }

    // Returns a rich ZH -> EN dictionary card for short Chinese words (1-4 chars), including dual phonetics for the primary term.
    func lookupChineseWord(_ rawQuery: String) async -> DictionaryEntry? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard InputClassifier.isShortChineseWord(trimmed) else { return nil }

        let key = "zh:\(trimmed)"
        if let cached = cache[key] {
            return cached
        }

        guard let root = await fetchJSON(query: trimmed, dictsParam: Self.zhDictsParam),
              let baseEntry = Self.parseChineseEntry(from: root) else {
            return nil
        }

        // Enrich the primary English equivalent with accurate US/UK IPA phonetics.
        var enriched = baseEntry
        if let phonetics = await lookupPhonetics(for: baseEntry.word) {
            enriched = DictionaryEntry(
                word: baseEntry.word,
                phonetic: phonetics.usPhonetic ?? phonetics.ukPhonetic,
                usPhonetic: phonetics.usPhonetic,
                ukPhonetic: phonetics.ukPhonetic,
                wordForms: [],
                examTags: [],
                meanings: baseEntry.meanings,
                phrases: [],
                englishEquivalents: baseEntry.englishEquivalents,
                examples: baseEntry.examples,
                summary: baseEntry.summary
            )
        }

        storeInCache(enriched, forKey: key)
        return enriched
    }

    // Enriches short Chinese -> English translations (1-2 English words) with US/UK IPA phonetics.
    func lookupPhonetics(for translatedText: String) async -> WordPhonetics? {
        guard let candidate = Self.cleanSingleOrShortEnglishTerm(from: translatedText) else {
            return nil
        }
        guard let entry = await lookupWord(candidate), entry.hasDualPhonetics else {
            return nil
        }
        return WordPhonetics(
            word: entry.word,
            usPhonetic: entry.usPhonetic,
            ukPhonetic: entry.ukPhonetic
        )
    }

    // MARK: - Network Fetch

    private func fetchJSON(query: String, dictsParam: String) async -> [String: Any]? {
        var components = URLComponents(string: "https://dict.youdao.com/jsonapi")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "dicts", value: dictsParam)
        ]
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            return root
        } catch {
            return nil
        }
    }

    // MARK: - English -> Chinese Parsing

    private static func parseEnglishEntry(from root: [String: Any], fallbackWord: String) -> DictionaryEntry? {
        guard let ec = root["ec"] as? [String: Any],
              let wordObj = extractPrimaryWordObject(from: ec) else {
            return nil
        }

        let meanings = extractMeanings(from: wordObj)
        guard !meanings.isEmpty else { return nil }

        let simpleObj = (root["simple"] as? [String: Any]).flatMap(extractPrimaryWordObject)
        let usPhonetic = formatIPA(
            (wordObj["usphone"] as? String) ?? (simpleObj?["usphone"] as? String)
        )
        let ukPhonetic = formatIPA(
            (wordObj["ukphone"] as? String) ?? (simpleObj?["ukphone"] as? String)
        )
        let fallbackPhonetic = usPhonetic ?? ukPhonetic ?? formatIPA(wordObj["phone"] as? String)

        let wordForms = extractWordForms(from: wordObj)
        let examTags = extractExamTags(from: ec)
        let phrases = extractPhrases(from: root)
        let examples = extractExamples(from: root)
        let displayWord = ((wordObj["return-phrase"] as? String) ?? fallbackWord)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = buildSummary(from: meanings)

        return DictionaryEntry(
            word: displayWord.isEmpty ? fallbackWord : displayWord,
            phonetic: fallbackPhonetic,
            usPhonetic: usPhonetic,
            ukPhonetic: ukPhonetic,
            wordForms: wordForms,
            examTags: examTags,
            meanings: meanings,
            phrases: phrases,
            englishEquivalents: [],
            examples: examples,
            summary: summary
        )
    }

    // MARK: - Chinese -> English Parsing

    private static func parseChineseEntry(from root: [String: Any]) -> DictionaryEntry? {
        let equivalents = extractChineseEquivalents(from: root)
        guard let primary = equivalents.first else { return nil }

        let examples = extractExamples(from: root)
        let summary = equivalents.prefix(3).map(\.text).joined(separator: "; ")

        return DictionaryEntry(
            word: primary.text,
            phonetic: nil,
            usPhonetic: nil,
            ukPhonetic: nil,
            wordForms: [],
            examTags: [],
            meanings: [],
            phrases: [],
            englishEquivalents: Array(equivalents.prefix(6)),
            examples: examples,
            summary: summary
        )
    }

    private static func extractChineseEquivalents(from root: [String: Any]) -> [EnglishEquivalent] {
        guard let ce = root["ce"] as? [String: Any],
              let wordObj = extractPrimaryWordObject(from: ce),
              let trs = wordObj["trs"] as? [[String: Any]] else {
            return []
        }

        var seen: Set<String> = []
        var result: [EnglishEquivalent] = []

        for entry in trs {
            guard let trList = entry["tr"] as? [[String: Any]] else { continue }
            for tr in trList {
                guard let l = tr["l"] as? [String: Any] else { continue }
                let term = extractLinkedEnglishTerm(from: l["i"])
                guard !term.isEmpty, !InputClassifier.containsChinese(term) else { continue }
                let dedupKey = term.lowercased()
                guard seen.insert(dedupKey).inserted else { continue }

                let pos = ((l["pos"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let rawNote = ((l["#tran"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let conciseNote = sanitizeChineseNote(rawNote)
                result.append(EnglishEquivalent(partOfSpeech: pos, text: term, explanation: conciseNote))
            }
        }
        return result
    }

    private static func extractLinkedEnglishTerm(from rawField: Any?) -> String {
        guard let items = rawField as? [Any] else { return "" }
        var pieces: [String] = []
        for item in items {
            if let str = item as? String {
                pieces.append(str)
            } else if let dict = item as? [String: Any], let text = dict["#text"] as? String {
                pieces.append(text)
            }
        }
        let joined = pieces.joined()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return joined
    }

    private static func sanitizeChineseNote(_ raw: String) -> String {
        guard !raw.isEmpty else { return "" }
        let clauses = raw
            .replacingOccurrences(of: ";", with: "；")
            .split(separator: "；")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("【名】") && !$0.contains("(人名)") && !$0.contains("（人名）") }
        return clauses.prefix(2).joined(separator: "；")
    }

    // MARK: - Shared Field Extractors

    private static func extractPrimaryWordObject(from container: [String: Any]) -> [String: Any]? {
        if let single = container["word"] as? [String: Any] {
            return single
        }
        if let list = container["word"] as? [[String: Any]] {
            return list.first
        }
        return nil
    }

    private static func extractMeanings(from wordObj: [String: Any]) -> [DictionaryMeaning] {
        guard let trs = wordObj["trs"] as? [[String: Any]] else { return [] }
        var result: [DictionaryMeaning] = []

        for entry in trs {
            guard let trList = entry["tr"] as? [[String: Any]] else { continue }
            for tr in trList {
                guard let l = tr["l"] as? [String: Any],
                      let items = l["i"] as? [String] else { continue }
                let joined = items.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !joined.isEmpty else { continue }

                let (pos, body) = splitPOSPrefix(from: joined)
                let senses = splitSenses(body)
                guard !senses.isEmpty else { continue }
                result.append(DictionaryMeaning(partOfSpeech: pos, definitions: senses))
            }
        }
        return result
    }

    private static func splitPOSPrefix(from raw: String) -> (pos: String, body: String) {
        let nsRange = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        if let match = posPattern.firstMatch(in: raw, range: nsRange),
           let posRange = Range(match.range(at: 1), in: raw),
           let fullRange = Range(match.range, in: raw) {
            let pos = String(raw[posRange]).replacingOccurrences(of: " ", with: "")
            let body = String(raw[fullRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            return (pos, body)
        }
        return ("释义", raw)
    }

    private static func splitSenses(_ body: String) -> [String] {
        body
            .replacingOccurrences(of: ";", with: "；")
            .split(separator: "；")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func extractWordForms(from wordObj: [String: Any]) -> [WordForm] {
        guard let wfs = wordObj["wfs"] as? [[String: Any]] else { return [] }
        var seen: Set<String> = []
        var forms: [WordForm] = []

        for item in wfs {
            guard let wf = item["wf"] as? [String: Any],
                  let name = (wf["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let value = (wf["value"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty, !value.isEmpty else {
                continue
            }
            let key = "\(name):\(value)"
            if seen.insert(key).inserted {
                forms.append(WordForm(label: name, value: value))
            }
        }
        return forms
    }

    private static func extractExamTags(from ec: [String: Any]) -> [String] {
        guard let rawTags = ec["exam_type"] as? [String] else { return [] }
        let unique = Array(
            NSOrderedSet(array: rawTags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
        ) as? [String] ?? []
        return unique.sorted { lhs, rhs in
            (tagPriority[lhs] ?? 99) < (tagPriority[rhs] ?? 99)
        }
    }

    private static func extractPhrases(from root: [String: Any]) -> [DictionaryPhrase] {
        guard let container = root["phrs"] as? [String: Any],
              let list = container["phrs"] as? [[String: Any]] else {
            return []
        }

        var seen: Set<String> = []
        var result: [DictionaryPhrase] = []

        for item in list {
            guard result.count < 5 else { break }
            guard let phr = item["phr"] as? [String: Any],
                  let hwL = (phr["headword"] as? [String: Any])?["l"] as? [String: Any],
                  let headword = (hwL["i"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let trs = phr["trs"] as? [[String: Any]],
                  let firstTr = trs.first?["tr"] as? [String: Any],
                  let trL = firstTr["l"] as? [String: Any],
                  let meaning = (trL["i"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !headword.isEmpty, !meaning.isEmpty,
                  seen.insert(headword.lowercased()).inserted else {
                continue
            }
            let conciseMeaning = splitSenses(meaning).prefix(2).joined(separator: "；")
            result.append(DictionaryPhrase(phrase: headword, meaning: conciseMeaning))
        }
        return result
    }

    private static func extractExamples(from root: [String: Any]) -> [DictionaryExample] {
        guard let part = root["blng_sents_part"] as? [String: Any],
              let pairs = part["sentence-pair"] as? [[String: Any]] else {
            return []
        }

        return pairs.prefix(3).compactMap { pair in
            let first = stripInlineTags((pair["sentence"] as? String) ?? "")
            let second = stripInlineTags((pair["sentence-translation"] as? String) ?? "")
            guard !first.isEmpty || !second.isEmpty else { return nil }

            // Youdao swaps sentence/translation order for Chinese queries; normalize to (english, chinese).
            if InputClassifier.containsChinese(first) && !second.isEmpty && !InputClassifier.containsChinese(second) {
                return DictionaryExample(english: second, chinese: first)
            }
            return DictionaryExample(english: first, chinese: second)
        }
    }

    private static func buildSummary(from meanings: [DictionaryMeaning]) -> String {
        let concise = meanings.prefix(2).map { meaning in
            let defs = meaning.definitions.prefix(3).joined(separator: "；")
            return meaning.partOfSpeech == "释义" ? defs : "\(meaning.partOfSpeech) \(defs)"
        }
        return concise.joined(separator: " | ")
    }

    private static func formatIPA(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let primary = raw
            .split(whereSeparator: { $0 == ";" || $0 == "；" })
            .first
            .map(String.init) ?? raw
        let cleaned = primary
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/[]"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return "/\(cleaned)/"
    }

    private static func stripInlineTags(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "<b>", with: "")
            .replacingOccurrences(of: "</b>", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func cleanSingleOrShortEnglishTerm(from raw: String) -> String? {
        let trimmed = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,!?;:\"'`()[]"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 30, !trimmed.contains("\n") else {
            return nil
        }
        guard !InputClassifier.containsChinese(trimmed) else { return nil }

        let disallowed = CharacterSet(charactersIn: ".,!?;:()[]{}\"'")
        guard trimmed.rangeOfCharacter(from: disallowed) == nil else { return nil }

        let words = trimmed.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty, words.count <= 2 else { return nil }
        return trimmed
    }

    // MARK: - Bounded Cache

    private func storeInCache(_ entry: DictionaryEntry, forKey key: String) {
        if cache[key] == nil {
            cacheOrder.append(key)
        }
        cache[key] = entry
        if cacheOrder.count > maxCacheEntries, let oldest = cacheOrder.first {
            cacheOrder.removeFirst()
            cache.removeValue(forKey: oldest)
        }
    }
}
