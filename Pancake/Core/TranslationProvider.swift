import Foundation

enum TranslationStreamEvent: Sendable {
    case partialText(String)
    case completed(translatedText: String, dictionary: DictionaryEntry?)
}

enum TranslationError: LocalizedError, Sendable {
    case emptyInput
    case invalidURL
    case networkFailure(String)
    case rateLimited
    case invalidResponse
    case localModelNotDownloaded(String)
    case localModelFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyInput:
            "请输入要翻译的内容。"
        case .invalidURL:
            "翻译服务地址无效。"
        case .networkFailure(let detail):
            "网络连接失败：\(detail)"
        case .rateLimited:
            "谷歌翻译请求过于频繁，请稍后再试或一键切换至本地模型。"
        case .invalidResponse:
            "翻译接口返回格式异常。"
        case .localModelNotDownloaded(let modelID):
            "本地模型 \(modelID) 尚未下载，请先在「设置 → 本地模型」中下载。"
        case .localModelFailed(let detail):
            "本地模型推理失败：\(detail)"
        }
    }
}

// Strategy interface implemented by Google and local MLX translation providers.
protocol TranslationProvider: Sendable {
    var engine: TranslationEngine { get }
    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationStreamEvent, Error>
}
