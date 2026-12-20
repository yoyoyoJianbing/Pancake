import Foundation
import MLXLMCommon

// Runs English <-> Chinese translation and word lookups locally on Apple Silicon via MLX.
final class MLXTranslationProvider: TranslationProvider, @unchecked Sendable {
    let engine: TranslationEngine = .localMLX
    private let modelManager: MLXModelManager
    private let settings: SettingsStore

    init(modelManager: MLXModelManager, settings: SettingsStore) {
        self.modelManager = modelManager
        self.settings = settings
    }

    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.runInference(request: request, continuation: continuation)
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

    private func runInference(
        request: TranslationRequest,
        continuation: AsyncThrowingStream<TranslationStreamEvent, Error>.Continuation
    ) async throws {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TranslationError.emptyInput }

        let modelID = await MainActor.run { settings.selectedModelID }
        let container = try await modelManager.ensureLoaded(modelID: modelID)
        defer {
            Task { @MainActor in
                self.modelManager.markActivityCompleted()
            }
        }

        let isDedicatedMTModel = Self.isDedicatedHunyuanMT(modelID)
        let (instructions, userPrompt, maxTokens) = buildPrompts(
            for: request,
            trimmedText: trimmed,
            isDedicatedHunyuanMT: isDedicatedMTModel
        )
        let session = ChatSession(
            container,
            instructions: instructions,
            generateParameters: GenerateParameters(maxTokens: maxTokens, temperature: 0.2),
            additionalContext: ["enable_thinking": false]
        )

        let expectsDictionaryJSON = request.mode == .word && !isDedicatedMTModel
        var accumulated = ""
        for try await chunk in session.streamResponse(to: userPrompt) {
            try Task.checkCancellation()
            accumulated += chunk
            let visible = DictionaryResponseParser.stripReasoningTags(from: accumulated)
            if !expectsDictionaryJSON && !visible.isEmpty {
                continuation.yield(.partialText(visible))
            }
        }

        let finalClean = DictionaryResponseParser.stripReasoningTags(from: accumulated)
        if expectsDictionaryJSON {
            let dictionary = DictionaryResponseParser.parseDictionary(
                word: trimmed,
                rawOutput: finalClean
            )
            let summary = dictionary?.summary ?? finalClean
            continuation.yield(.completed(translatedText: summary, dictionary: dictionary))
        } else {
            continuation.yield(.completed(translatedText: finalClean, dictionary: nil))
        }
        continuation.finish()
    }

    private static func isDedicatedHunyuanMT(_ modelID: String) -> Bool {
        let lower = modelID.lowercased()
        return lower.contains("hy-mt") || lower.contains("hunyuan-mt")
    }

    private func buildPrompts(
        for request: TranslationRequest,
        trimmedText: String,
        isDedicatedHunyuanMT: Bool
    ) -> (instructions: String?, prompt: String, maxTokens: Int) {
        if isDedicatedHunyuanMT {
            // Official Tencent HY-MT1.5 prompt template for ZH <-> EN translation
            let targetChineseName = request.direction.target == .chinese ? "中文" : "英语"
            let prompt = """
            将以下文本翻译为\(targetChineseName)，注意只需要输出翻译后的结果，不要额外解释：

            \(trimmedText)
            """
            return (nil, prompt, 768)
        }

        let sourceName = request.direction.source == .chinese ? "Simplified Chinese" : "English"
        let targetName = request.direction.target == .chinese ? "Simplified Chinese" : "English"

        if request.mode == .word {
            let instructions = """
            You are a concise bilingual English-Chinese dictionary assistant.
            Return ONLY valid JSON with no markdown code fences and no extra commentary.
            Schema:
            {"phonetic":"/IPA or pinyin/","summary":"short translation","meanings":[{"pos":"n./v./adj.","definitions":["meaning 1","meaning 2"]}],"examples":[{"en":"English example sentence","zh":"中文例句翻译"}]}
            Provide 1-3 meanings and 1-2 natural bilingual examples.
            """
            let prompt = "Define and translate from \(sourceName) to \(targetName): \(trimmedText)"
            return (instructions, prompt, 384)
        }

        let instructions = """
        You are an expert English-Chinese translator.
        Automatically detect the context and register of the source text and choose the most natural, accurate style:
        - Casual or spoken expressions: natural, idiomatic everyday phrasing.
        - Technical or programming text: precise domain terminology; keep code tokens, identifiers, and standard acronyms intact.
        - Formal, business, or academic prose: clear, concise, polished phrasing.
        Output ONLY the final translation in \(targetName), with no explanations, quotes, or prefixes.
        """
        let prompt = "Translate the following \(sourceName) text into \(targetName):\n\n\(trimmedText)"
        return (instructions, prompt, 768)
    }
}
