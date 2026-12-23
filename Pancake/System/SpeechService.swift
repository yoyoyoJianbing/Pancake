import AVFoundation
import Foundation

enum SpeechTarget: Equatable, Sendable {
    case source
    case translation
    case dictionaryWord
    case wordAccent(SpeechAccent)
    case example(String)
}

enum SpeechPlaybackState: Equatable, Sendable {
    case idle
    case loading(SpeechTarget)
    case playing(SpeechTarget)

    var activeTarget: SpeechTarget? {
        switch self {
        case .idle: nil
        case .loading(let target), .playing(let target): target
        }
    }
}

// Coordinates tiered speech synthesis: memory cache -> Youdao / Edge Neural / Google -> macOS Neural fallback.
@MainActor
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    private let settings: SettingsStore
    private let providers: [any SpeechAudioProvider]
    private let synthesizer = AVSpeechSynthesizer()
    private let audioCache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.countLimit = 80
        cache.totalCostLimit = 20 * 1024 * 1024
        return cache
    }()

    private var audioPlayer: AVAudioPlayer?
    private var activeTask: Task<Void, Never>?
    private var playbackGeneration: UInt64 = 0
    private var cachedBestVoices: [String: AVSpeechSynthesisVoice] = [:]
    private(set) var state: SpeechPlaybackState = .idle

    var onStateChanged: ((SpeechPlaybackState) -> Void)?

    init(settings: SettingsStore) {
        self.settings = settings
        self.providers = [
            YoudaoSpeechProvider(),
            EdgeNeuralSpeechProvider(),
            GoogleSpeechProvider()
        ]
        super.init()
        synthesizer.delegate = self
    }

    func speak(
        _ text: String,
        language: TranslationLanguage,
        target: SpeechTarget = .source,
        accentOverride: SpeechAccent? = nil
    ) {
        // Clicking the currently loading or playing button acts as an immediate stop toggle.
        if state.activeTarget == target {
            stop()
            return
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        stopPlaybackOnly()
        playbackGeneration &+= 1
        let generation = playbackGeneration

        let isChinese: Bool
        switch language {
        case .chinese:
            isChinese = true
        case .english:
            isChinese = false
        case .auto:
            isChinese = InputClassifier.containsChinese(trimmed)
        }

        let request = SpeechRequest(
            text: trimmed,
            isChinese: isChinese,
            accent: accentOverride ?? settings.speechAccent
        )

        // Instant zero-latency playback when previously fetched audio is cached in memory.
        if let cached = audioCache.object(forKey: request.cacheKey as NSString) {
            if playAudioData(cached as Data) {
                setState(.playing(target))
                return
            }
            audioCache.removeObject(forKey: request.cacheKey as NSString)
        }

        setState(.loading(target))

        let chain = providers
        activeTask = Task { [weak self] in
            var resolvedAudio: Data?
            for provider in chain {
                guard !Task.isCancelled else { return }
                if let audio = await provider.fetchAudio(for: request) {
                    resolvedAudio = audio
                    break
                }
            }

            guard let self, !Task.isCancelled, self.playbackGeneration == generation else { return }
            self.activeTask = nil

            if let data = resolvedAudio, self.playAudioData(data) {
                self.audioCache.setObject(
                    data as NSData,
                    forKey: request.cacheKey as NSString,
                    cost: data.count
                )
                self.setState(.playing(target))
                return
            }

            // Offline or all remote tiers failed: seamlessly fall back to best local macOS voice.
            self.setState(.playing(target))
            self.speakWithSystemVoice(for: request)
        }
    }

    func stop() {
        playbackGeneration &+= 1
        stopPlaybackOnly()
        setState(.idle)
    }

    private func setState(_ newState: SpeechPlaybackState) {
        guard state != newState else { return }
        state = newState
        onStateChanged?(newState)
    }

    // MARK: - Playback Engines

    private func stopPlaybackOnly() {
        activeTask?.cancel()
        activeTask = nil

        if let player = audioPlayer {
            player.delegate = nil
            player.stop()
            audioPlayer = nil
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func playAudioData(_ data: Data) -> Bool {
        do {
            let player = try AVAudioPlayer(data: data)
            player.delegate = self
            guard player.prepareToPlay(), player.play() else { return false }
            audioPlayer = player
            return true
        } catch {
            return false
        }
    }

    private func speakWithSystemVoice(for request: SpeechRequest) {
        let utterance = AVSpeechUtterance(string: request.text)
        utterance.voice = bestSystemVoice(for: request.locale)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }

    // Picks the highest-quality installed macOS voice (Premium/Neural > Enhanced > Default), avoiding robotic Eloquence voices.
    private func bestSystemVoice(for locale: String) -> AVSpeechSynthesisVoice? {
        if let cached = cachedBestVoices[locale] {
            return cached
        }

        let normalizedTarget = locale.lowercased()
        let languagePrefix = String(normalizedTarget.prefix(2))
        let allVoices = AVSpeechSynthesisVoice.speechVoices()

        let exactMatches = allVoices.filter { $0.language.lowercased() == normalizedTarget }
        let candidates = exactMatches.isEmpty
            ? allVoices.filter { $0.language.lowercased().hasPrefix(languagePrefix) }
            : exactMatches

        let best = candidates.max { voiceScore($0) < voiceScore($1) }
            ?? AVSpeechSynthesisVoice(language: locale)

        if let best {
            cachedBestVoices[locale] = best
        }
        return best
    }

    private func voiceScore(_ voice: AVSpeechSynthesisVoice) -> Int {
        var score = voice.quality.rawValue * 100
        let identifier = voice.identifier.lowercased()

        if identifier.contains("neural") || identifier.contains("siri") {
            score += 40
        }
        if identifier.contains("premium") {
            score += 30
        } else if identifier.contains("enhanced") {
            score += 20
        }
        if identifier.contains("eloquence") || identifier.contains("novelty") {
            score -= 80
        }
        return score
    }

    // MARK: - AVAudioPlayerDelegate

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedID = ObjectIdentifier(player)
        Task { @MainActor in
            if let current = self.audioPlayer, ObjectIdentifier(current) == finishedID {
                self.audioPlayer = nil
                self.setState(.idle)
            }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let failedID = ObjectIdentifier(player)
        Task { @MainActor in
            if let current = self.audioPlayer, ObjectIdentifier(current) == failedID {
                self.audioPlayer = nil
                self.setState(.idle)
            }
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            if self.audioPlayer == nil, self.activeTask == nil {
                self.setState(.idle)
            }
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            if self.audioPlayer == nil, self.activeTask == nil {
                self.setState(.idle)
            }
        }
    }
}
