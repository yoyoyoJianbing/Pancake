import Foundation
import Carbon.HIToolbox

// MARK: - Translation Engine & Language Types

enum TranslationEngine: String, CaseIterable, Identifiable, Codable, Sendable {
    case localMLX
    case google

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .localMLX: "本地模型"
        case .google: "谷歌翻译"
        }
    }

    var systemImage: String {
        switch self {
        case .localMLX: "cpu"
        case .google: "globe"
        }
    }

    var alternate: TranslationEngine {
        self == .localMLX ? .google : .localMLX
    }
}

enum TranslationLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto
    case english
    case chinese

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .auto: "自动"
        case .english: "英文"
        case .chinese: "中文"
        }
    }

    var googleCode: String {
        switch self {
        case .auto: "auto"
        case .english: "en"
        case .chinese: "zh-CN"
        }
    }

    var speechLocale: String {
        switch self {
        case .chinese: "zh-CN"
        case .english, .auto: "en-US"
        }
    }
}

enum SpeechAccent: String, CaseIterable, Identifiable, Codable, Sendable {
    case us
    case uk

    var id: String { rawValue }

    var englishLocale: String {
        switch self {
        case .us: "en-US"
        case .uk: "en-GB"
        }
    }

    var youdaoType: Int {
        switch self {
        case .uk: 1
        case .us: 2
        }
    }
}

struct LanguageDirection: Equatable, Sendable {
    var source: TranslationLanguage
    var target: TranslationLanguage

    static let englishToChinese = LanguageDirection(source: .english, target: .chinese)
    static let chineseToEnglish = LanguageDirection(source: .chinese, target: .english)

    var swapped: LanguageDirection {
        LanguageDirection(source: target, target: source)
    }

    var label: String {
        "\(source.displayName) → \(target.displayName)"
    }
}

enum TranslationStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case accurate
    case technical
    case colloquial
    case academic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .accurate: "默认精准"
        case .technical: "技术文档"
        case .colloquial: "地道口语"
        case .academic: "学术润色"
        }
    }

    var promptGuidance: String {
        switch self {
        case .accurate:
            "Produce an accurate, natural, and idiomatic translation preserving original meaning and tone."
        case .technical:
            "Use precise software engineering and technical terminology. Keep identifiers, code tokens, and standard acronyms intact."
        case .colloquial:
            "Translate into natural, conversational, everyday phrasing that sounds like a native speaker."
        case .academic:
            "Use formal, concise, publication-grade academic phrasing with accurate terminology."
        }
    }
}

enum QueryMode: String, Codable, Sendable {
    case word
    case sentence
}

// MARK: - Dictionary & Translation Output

struct DictionaryMeaning: Identifiable, Codable, Equatable, Sendable {
    var id: String { "\(partOfSpeech)-\(definitions.joined(separator: ";"))" }
    let partOfSpeech: String
    let definitions: [String]
}

struct DictionaryExample: Identifiable, Codable, Equatable, Sendable {
    var id: String { "\(english)|\(chinese)" }
    let english: String
    let chinese: String
}

struct WordForm: Identifiable, Codable, Equatable, Sendable {
    var id: String { "\(label)-\(value)" }
    let label: String
    let value: String
}

struct DictionaryPhrase: Identifiable, Codable, Equatable, Sendable {
    var id: String { "\(phrase)-\(meaning)" }
    let phrase: String
    let meaning: String
}

struct EnglishEquivalent: Identifiable, Codable, Equatable, Sendable {
    var id: String { "\(partOfSpeech)-\(text)" }
    let partOfSpeech: String
    let text: String
    let explanation: String
}

struct WordPhonetics: Equatable, Sendable {
    let word: String
    let usPhonetic: String?
    let ukPhonetic: String?

    var hasAny: Bool {
        !(usPhonetic ?? "").isEmpty || !(ukPhonetic ?? "").isEmpty
    }
}

struct DictionaryEntry: Codable, Equatable, Sendable {
    let word: String
    let phonetic: String?
    let usPhonetic: String?
    let ukPhonetic: String?
    let wordForms: [WordForm]
    let examTags: [String]
    let meanings: [DictionaryMeaning]
    let phrases: [DictionaryPhrase]
    let englishEquivalents: [EnglishEquivalent]
    let examples: [DictionaryExample]
    let summary: String

    init(
        word: String,
        phonetic: String?,
        usPhonetic: String? = nil,
        ukPhonetic: String? = nil,
        wordForms: [WordForm] = [],
        examTags: [String] = [],
        meanings: [DictionaryMeaning],
        phrases: [DictionaryPhrase] = [],
        englishEquivalents: [EnglishEquivalent] = [],
        examples: [DictionaryExample],
        summary: String
    ) {
        self.word = word
        self.phonetic = phonetic
        self.usPhonetic = usPhonetic
        self.ukPhonetic = ukPhonetic
        self.wordForms = wordForms
        self.examTags = examTags
        self.meanings = meanings
        self.phrases = phrases
        self.englishEquivalents = englishEquivalents
        self.examples = examples
        self.summary = summary
    }

    // Backward-compatible decoding for historical SwiftData records.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.word = try container.decode(String.self, forKey: .word)
        self.phonetic = try container.decodeIfPresent(String.self, forKey: .phonetic)
        self.usPhonetic = try container.decodeIfPresent(String.self, forKey: .usPhonetic)
        self.ukPhonetic = try container.decodeIfPresent(String.self, forKey: .ukPhonetic)
        self.wordForms = try container.decodeIfPresent([WordForm].self, forKey: .wordForms) ?? []
        self.examTags = try container.decodeIfPresent([String].self, forKey: .examTags) ?? []
        self.meanings = try container.decode([DictionaryMeaning].self, forKey: .meanings)
        self.phrases = try container.decodeIfPresent([DictionaryPhrase].self, forKey: .phrases) ?? []
        self.englishEquivalents = try container.decodeIfPresent([EnglishEquivalent].self, forKey: .englishEquivalents) ?? []
        self.examples = try container.decode([DictionaryExample].self, forKey: .examples)
        self.summary = try container.decode(String.self, forKey: .summary)
    }

    var preferredPhonetic: String {
        if let us = usPhonetic, !us.isEmpty { return us }
        if let uk = ukPhonetic, !uk.isEmpty { return uk }
        return phonetic ?? ""
    }

    var hasDualPhonetics: Bool {
        !(usPhonetic ?? "").isEmpty || !(ukPhonetic ?? "").isEmpty
    }

    var primaryExampleText: String {
        guard let first = examples.first else { return "" }
        if first.chinese.isEmpty {
            return first.english
        }
        return "\(first.english)\n\(first.chinese)"
    }
}

struct TranslationRequest: Sendable {
    let text: String
    let mode: QueryMode
    let direction: LanguageDirection
    let style: TranslationStyle
}

struct TranslationOutput: Equatable, Sendable {
    var engine: TranslationEngine
    var mode: QueryMode
    var direction: LanguageDirection
    var translatedText: String
    var dictionary: DictionaryEntry?
    var wordPhonetics: WordPhonetics? = nil
    var isStreaming: Bool
    var errorMessage: String?

    var copyableText: String {
        if let dictionary, !dictionary.summary.isEmpty {
            return dictionary.summary
        }
        return translatedText
    }
}

// MARK: - Local MLX Model Configuration

struct LocalModelPreset: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    let tierLabel: String
    let sizeDescription: String
    let summary: String
    let isCustom: Bool

    static let recommendedDefaultID = "mlx-community/Qwen3-4B-4bit"

    static let defaults: [LocalModelPreset] = [
        LocalModelPreset(
            id: "mlx-community/HY-MT1.5-1.8B-4bit",
            name: "HY-MT1.5 1.8B (4-bit)",
            tierLabel: "翻译专精",
            sizeDescription: "~1.0 GB",
            summary: "腾讯混元专用翻译小模型，仅约 1 GB 体积即可获得出色的英汉句段翻译质量。",
            isCustom: false
        ),
        LocalModelPreset(
            id: "mlx-community/Qwen3-1.7B-4bit",
            name: "Qwen3 1.7B (4-bit)",
            tierLabel: "超轻全能",
            sizeDescription: "~1.0 GB",
            summary: "1 GB 级超轻模型，兼顾英文词典查词卡片与流畅英汉互译。",
            isCustom: false
        ),
        LocalModelPreset(
            id: "mlx-community/Qwen2.5-3B-Instruct-4bit",
            name: "Qwen2.5 3B (4-bit)",
            tierLabel: "轻量极速",
            sizeDescription: "~1.8 GB",
            summary: "响应极快、内存占用低，适合日常高频查词与短句翻译。",
            isCustom: false
        ),
        LocalModelPreset(
            id: "mlx-community/Qwen3-4B-4bit",
            name: "Qwen3 4B (4-bit)",
            tierLabel: "均衡推荐",
            sizeDescription: "~2.3 GB",
            summary: "英汉互译质量与速度兼顾，推荐作为主力本地翻译模型。",
            isCustom: false
        ),
        LocalModelPreset(
            id: "mlx-community/Qwen2.5-7B-Instruct-4bit",
            name: "Qwen2.5 7B (4-bit)",
            tierLabel: "高精旗舰",
            sizeDescription: "~4.3 GB",
            summary: "长难句、技术文档和学术润色表现出色（建议 16GB+ 内存）。",
            isCustom: false
        )
    ]
}

enum HuggingFaceMirror: String, CaseIterable, Identifiable, Codable, Sendable {
    case official
    case hfMirror
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .official: "官方源 (huggingface.co)"
        case .hfMirror: "国内镜像 (hf-mirror.com)"
        case .custom: "自定义镜像"
        }
    }

    var defaultURLString: String {
        switch self {
        case .official: "https://huggingface.co"
        case .hfMirror: "https://hf-mirror.com"
        case .custom: "https://hf-mirror.com"
        }
    }
}

// MARK: - Global Hotkey Model

struct HotkeyShortcut: Codable, Equatable, Sendable {
    var keyCode: UInt32
    var carbonModifiers: UInt32

    static let defaultTogglePanel = HotkeyShortcut(
        keyCode: UInt32(kVK_Space),
        carbonModifiers: UInt32(optionKey)
    )

    static let defaultSelectionTranslate = HotkeyShortcut(
        keyCode: UInt32(kVK_ANSI_D),
        carbonModifiers: UInt32(optionKey)
    )

    var displayString: String {
        var parts: [String] = []
        if carbonModifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if carbonModifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if carbonModifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if carbonModifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        parts.append(Self.keyLabel(for: keyCode))
        return parts.joined(separator: " ")
    }

    private static func keyLabel(for code: UInt32) -> String {
        let map: [Int: String] = [
            kVK_Space: "Space",
            kVK_Return: "↩",
            kVK_Tab: "⇥",
            kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D",
            kVK_ANSI_E: "E", kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H",
            kVK_ANSI_I: "I", kVK_ANSI_J: "J", kVK_ANSI_K: "K", kVK_ANSI_L: "L",
            kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O", kVK_ANSI_P: "P",
            kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
            kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X",
            kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z",
            kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3",
            kVK_ANSI_4: "4", kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7",
            kVK_ANSI_8: "8", kVK_ANSI_9: "9"
        ]
        return map[Int(code)] ?? "Key(\(code))"
    }
}
