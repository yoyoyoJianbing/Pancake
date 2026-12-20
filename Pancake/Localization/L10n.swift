import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case english
    case simplifiedChinese

    var id: String { rawValue }

    var isChinese: Bool {
        switch self {
        case .simplifiedChinese:
            return true
        case .english:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return preferred.hasPrefix("zh")
        }
    }
}

// Idiomatic English & Simplified Chinese product copy (no literal word-for-word translations).
enum L10n {
    static func text(_ zh: String, en: String, language: AppLanguage) -> String {
        language.isChinese ? zh : en
    }

    // MARK: - Engines & Models

    static func engineName(_ engine: TranslationEngine, lang: AppLanguage) -> String {
        switch engine {
        case .localMLX: text("本地模型", en: "On-Device", language: lang)
        case .google: text("谷歌翻译", en: "Google", language: lang)
        }
    }

    static func engineSubtitle(_ engine: TranslationEngine, lang: AppLanguage) -> String {
        switch engine {
        case .localMLX: text("离线私密 · 语境更准", en: "Private & context-aware", language: lang)
        case .google: text("零内存 · 秒级响应", en: "Instant & zero memory", language: lang)
        }
    }

    static func directionShort(_ language: TranslationLanguage, lang: AppLanguage) -> String {
        switch language {
        case .chinese: text("中", en: "ZH", language: lang)
        case .english, .auto: text("英", en: "EN", language: lang)
        }
    }

    static func modelTier(_ preset: LocalModelPreset, lang: AppLanguage) -> String {
        if preset.isCustom {
            return text("自定义", en: "Custom", language: lang)
        }
        switch preset.id {
        case "mlx-community/HY-MT1.5-1.8B-4bit":
            return text("翻译专精", en: "MT Specialist", language: lang)
        case "mlx-community/Qwen3-1.7B-4bit":
            return text("超轻全能", en: "Compact", language: lang)
        case "mlx-community/Qwen2.5-3B-Instruct-4bit":
            return text("轻量极速", en: "Fast", language: lang)
        case "mlx-community/Qwen3-4B-4bit":
            return text("均衡推荐", en: "Balanced", language: lang)
        case "mlx-community/Qwen2.5-7B-Instruct-4bit":
            return text("高精旗舰", en: "High Quality", language: lang)
        default:
            return preset.tierLabel
        }
    }

    static func modelSummary(_ preset: LocalModelPreset, lang: AppLanguage) -> String {
        if preset.isCustom {
            return preset.id
        }
        switch preset.id {
        case "mlx-community/HY-MT1.5-1.8B-4bit":
            return text(
                "腾讯混元专用翻译小模型，仅约 1 GB 体积即可获得出色的英汉句段翻译质量。",
                en: "Tencent Hunyuan's dedicated translation model — crisp accuracy in ~1 GB.",
                language: lang
            )
        case "mlx-community/Qwen3-1.7B-4bit":
            return text(
                "1 GB 级超轻模型，兼顾英文词典查词卡片与流畅英汉互译。",
                en: "Ultra-compact ~1 GB all-rounder for both dictionary lookups and sentences.",
                language: lang
            )
        case "mlx-community/Qwen2.5-3B-Instruct-4bit":
            return text(
                "响应极快、内存占用低，适合日常高频查词与短句翻译。",
                en: "Fast responses with low memory usage for everyday lookups.",
                language: lang
            )
        case "mlx-community/Qwen3-4B-4bit":
            return text(
                "英汉互译质量与速度兼顾，推荐作为主力本地翻译模型。",
                en: "Best balance of speed and translation quality for daily use.",
                language: lang
            )
        case "mlx-community/Qwen2.5-7B-Instruct-4bit":
            return text(
                "长难句、技术文档和学术文本表现出色（建议 16GB+ 内存）。",
                en: "Richer nuance for long passages and technical prose (16GB+ RAM recommended).",
                language: lang
            )
        default:
            return preset.summary
        }
    }

    static func modelSize(_ preset: LocalModelPreset, lang: AppLanguage) -> String {
        if preset.isCustom {
            return text("按模型而定", en: "Varies", language: lang)
        }
        return preset.sizeDescription
    }

    static func mirrorShortName(_ mirror: HuggingFaceMirror, lang: AppLanguage) -> String {
        switch mirror {
        case .official: text("官方源", en: "Official", language: lang)
        case .hfMirror: text("国内镜像", en: "HF Mirror", language: lang)
        case .custom: text("自定义", en: "Custom", language: lang)
        }
    }

    static func languageOptionName(_ option: AppLanguage, lang: AppLanguage) -> String {
        switch option {
        case .system: text("跟随系统", en: "System", language: lang)
        case .simplifiedChinese: "简体中文"
        case .english: "English"
        }
    }

    static func speechAccentName(_ accent: SpeechAccent, lang: AppLanguage) -> String {
        switch accent {
        case .us: text("美音 (US)", en: "American (US)", language: lang)
        case .uk: text("英音 (UK)", en: "British (UK)", language: lang)
        }
    }

    // MARK: - Error Messages

    static func errorDescription(_ error: TranslationError, lang: AppLanguage) -> String {
        switch error {
        case .emptyInput:
            return text("请输入要翻译的内容。", en: "Enter text to translate.", language: lang)
        case .invalidURL:
            return text("翻译服务地址无效。", en: "Invalid translation endpoint.", language: lang)
        case .networkFailure(let detail):
            return text("网络连接失败：\(detail)", en: "Network error: \(detail)", language: lang)
        case .rateLimited:
            return text(
                "谷歌翻译请求过于频繁，请稍后再试或切换至本地模型。",
                en: "Google Translate is temporarily rate-limited. Try again shortly or switch to On-Device.",
                language: lang
            )
        case .invalidResponse:
            return text("翻译结果解析失败。", en: "Unexpected response from translation service.", language: lang)
        case .localModelNotDownloaded(let modelID):
            let name = modelID.components(separatedBy: "/").last ?? modelID
            return text(
                "尚未下载本地模型 \(name)，请先在「设置 → 本地模型」中下载。",
                en: "Model \(name) isn't downloaded yet. Download it in Settings → Models.",
                language: lang
            )
        case .localModelFailed(let detail):
            return text("本地模型运行出错：\(detail)", en: "On-device model error: \(detail)", language: lang)
        }
    }
}
