import Foundation
import Observation
import SwiftData

// Coordinates query classification, active provider execution, streaming state, and SwiftData persistence.
@Observable
@MainActor
final class TranslationCoordinator {
    let settings: SettingsStore
    let modelManager: MLXModelManager
    let speechService: SpeechService

    private let providers: [TranslationEngine: any TranslationProvider]
    private var modelContext: ModelContext?
    private var activeTask: Task<Void, Never>?
    private var autoTranslateTask: Task<Void, Never>?
    private var lastSubmittedSignature: TranslationSignature?

    private struct TranslationSignature: Equatable {
        let text: String
        let engine: TranslationEngine
        let direction: LanguageDirection
    }

    var inputText: String = ""
    var activeEngine: TranslationEngine
    var manualDirection: LanguageDirection?
    var output: TranslationOutput?
    var isTranslating: Bool = false
    var speechState: SpeechPlaybackState = .idle
    var isCurrentEntrySavedInVocab: Bool = false

    init(
        settings: SettingsStore,
        modelManager: MLXModelManager,
        speechService: SpeechService
    ) {
        self.settings = settings
        self.modelManager = modelManager
        self.speechService = speechService
        self.activeEngine = settings.defaultEngine

        let google = GoogleTranslationProvider()
        let mlx = MLXTranslationProvider(modelManager: modelManager, settings: settings)
        self.providers = [
            .google: google,
            .localMLX: mlx
        ]

        self.speechService.onStateChanged = { [weak self] newState in
            self?.speechState = newState
        }
    }

    func attachModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    var resolvedDirection: LanguageDirection {
        InputClassifier.resolveDirection(for: inputText, override: manualDirection)
    }

    func swapDirection() {
        let current = resolvedDirection
        manualDirection = current.swapped
        if !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            translateCurrentInput()
        }
    }

    func selectEngine(_ engine: TranslationEngine) {
        activeEngine = engine
        settings.defaultEngine = engine
        if !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            translateCurrentInput()
        }
    }

    func selectStyle(_ style: TranslationStyle) {
        settings.translationStyle = style
        if activeEngine == .localMLX,
           !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            translateCurrentInput()
        }
    }

    func handleInputEdited(_ newValue: String, isComposingIME: Bool, isPaste: Bool) {
        autoTranslateTask?.cancel()

        // Pause auto-translation while macOS IME composition (e.g. Pinyin) is still in progress
        guard !isComposingIME else { return }

        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            activeTask?.cancel()
            manualDirection = nil
            lastSubmittedSignature = nil
            output = nil
            isTranslating = false
            isCurrentEntrySavedInVocab = false
            return
        }

        let direction = InputClassifier.resolveDirection(for: trimmed, override: manualDirection)
        let candidateSignature = TranslationSignature(
            text: trimmed,
            engine: activeEngine,
            direction: direction
        )
        if candidateSignature == lastSubmittedSignature, output?.errorMessage == nil {
            return
        }

        // Fast trigger on paste; gentler debounce while actively typing (longer for local MLX GPU)
        let delayMilliseconds: Int
        if isPaste {
            delayMilliseconds = 180
        } else {
            delayMilliseconds = activeEngine == .localMLX ? 900 : 550
        }

        autoTranslateTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(delayMilliseconds))
                guard !Task.isCancelled else { return }
                self?.translateCurrentInput()
            } catch {
                // Cancelled by subsequent keystroke
            }
        }
    }

    func translate(text: String) {
        autoTranslateTask?.cancel()
        inputText = text
        manualDirection = nil
        translateCurrentInput()
    }

    func translateCurrentInput() {
        autoTranslateTask?.cancel()
        activeTask?.cancel()

        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            lastSubmittedSignature = nil
            output = nil
            isTranslating = false
            isCurrentEntrySavedInVocab = false
            return
        }

        let mode = InputClassifier.classifyMode(for: trimmed)
        let direction = InputClassifier.resolveDirection(for: trimmed, override: manualDirection)
        let engine = activeEngine
        let style = settings.translationStyle
        lastSubmittedSignature = TranslationSignature(
            text: trimmed,
            engine: engine,
            direction: direction
        )
        let request = TranslationRequest(
            text: trimmed,
            mode: mode,
            direction: direction,
            style: style
        )

        guard let provider = providers[engine] else { return }

        isTranslating = true
        output = TranslationOutput(
            engine: engine,
            mode: mode,
            direction: direction,
            translatedText: "",
            dictionary: nil,
            isStreaming: true,
            errorMessage: nil
        )
        refreshVocabBookmarkState(for: trimmed)

        activeTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await event in provider.translate(request) {
                    try Task.checkCancellation()
                    switch event {
                    case .partialText(let partial):
                        self.output?.translatedText = partial
                    case .completed(let finalText, let dictionary):
                        self.output = TranslationOutput(
                            engine: engine,
                            mode: mode,
                            direction: direction,
                            translatedText: finalText,
                            dictionary: dictionary,
                            isStreaming: false,
                            errorMessage: nil
                        )
                        self.isTranslating = false
                        self.saveHistoryRecord(
                            sourceText: trimmed,
                            translatedText: finalText,
                            mode: mode,
                            engine: engine,
                            direction: direction,
                            dictionary: dictionary
                        )
                    }
                }
                self.isTranslating = false
                if self.output?.isStreaming == true {
                    self.output?.isStreaming = false
                }
            } catch is CancellationError {
                self.isTranslating = false
            } catch {
                self.isTranslating = false
                let message: String
                if let translationError = error as? TranslationError {
                    message = L10n.errorDescription(translationError, lang: self.settings.appLanguage)
                } else {
                    message = error.localizedDescription
                }
                self.output = TranslationOutput(
                    engine: engine,
                    mode: mode,
                    direction: direction,
                    translatedText: "",
                    dictionary: nil,
                    isStreaming: false,
                    errorMessage: message
                )
            }
        }
    }

    func clearInput() {
        autoTranslateTask?.cancel()
        activeTask?.cancel()
        speechService.stop()
        inputText = ""
        manualDirection = nil
        lastSubmittedSignature = nil
        output = nil
        isTranslating = false
        isCurrentEntrySavedInVocab = false
    }

    func speakSource() {
        speechService.speak(inputText, language: resolvedDirection.source, target: .source)
    }

    func speakDictionaryWord() {
        let word = output?.dictionary?.word ?? inputText
        speechService.speak(word, language: .english, target: .dictionaryWord)
    }

    func speakTranslation() {
        guard let text = output?.copyableText, !text.isEmpty else { return }
        speechService.speak(text, language: resolvedDirection.target, target: .translation)
    }

    func speakButtonPhase(for target: SpeechTarget) -> SpeakButtonPhase {
        switch speechState {
        case .loading(let active) where active == target:
            .loading
        case .playing(let active) where active == target:
            .playing
        default:
            .idle
        }
    }

    // MARK: - History & Vocabulary Persistence

    func toggleVocabBookmark() {
        guard let modelContext else { return }
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let output, !output.copyableText.isEmpty else { return }

        let normalized = trimmed.lowercased()
        let descriptor = FetchDescriptor<VocabEntry>(
            predicate: #Predicate { $0.normalizedWord == normalized }
        )

        if let existing = try? modelContext.fetch(descriptor).first {
            modelContext.delete(existing)
            try? modelContext.save()
            isCurrentEntrySavedInVocab = false
        } else {
            let entry = VocabEntry(
                word: trimmed,
                phonetic: output.dictionary?.phonetic ?? "",
                meaningSummary: output.copyableText,
                exampleSentence: output.dictionary?.primaryExampleText ?? ""
            )
            modelContext.insert(entry)
            try? modelContext.save()
            isCurrentEntrySavedInVocab = true
        }
    }

    func loadRecordIntoPanel(_ record: TranslationRecord) {
        autoTranslateTask?.cancel()
        activeTask?.cancel()
        inputText = record.sourceText
        manualDirection = record.direction
        activeEngine = record.engine
        lastSubmittedSignature = TranslationSignature(
            text: record.sourceText.trimmingCharacters(in: .whitespacesAndNewlines),
            engine: record.engine,
            direction: record.direction
        )
        output = TranslationOutput(
            engine: record.engine,
            mode: record.mode,
            direction: record.direction,
            translatedText: record.translatedText,
            dictionary: record.decodedDictionary,
            isStreaming: false,
            errorMessage: nil
        )
        isTranslating = false
        refreshVocabBookmarkState(for: record.sourceText)
    }

    private func refreshVocabBookmarkState(for text: String) {
        guard let modelContext else {
            isCurrentEntrySavedInVocab = false
            return
        }
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let descriptor = FetchDescriptor<VocabEntry>(
            predicate: #Predicate { $0.normalizedWord == normalized }
        )
        isCurrentEntrySavedInVocab = ((try? modelContext.fetchCount(descriptor)) ?? 0) > 0
    }

    private func saveHistoryRecord(
        sourceText: String,
        translatedText: String,
        mode: QueryMode,
        engine: TranslationEngine,
        direction: LanguageDirection,
        dictionary: DictionaryEntry?
    ) {
        guard let modelContext, !translatedText.isEmpty else { return }
        let record = TranslationRecord(
            sourceText: sourceText,
            translatedText: translatedText,
            mode: mode,
            engine: engine,
            direction: direction,
            dictionary: dictionary
        )
        modelContext.insert(record)
        try? modelContext.save()
    }
}
