import Foundation
import HuggingFace
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Observation
import Tokenizers

enum ModelDownloadState: Equatable {
    case notDownloaded
    case downloading(progress: Double)
    case downloaded(sizeBytes: Int64)
    case failed(String)

    var isDownloaded: Bool {
        if case .downloaded = self { return true }
        return false
    }

    var isDownloading: Bool {
        if case .downloading = self { return true }
        return false
    }
}

enum ModelRuntimeState: Equatable {
    case idle
    case loading(modelID: String)
    case ready(modelID: String)

    var loadedModelID: String? {
        if case .ready(let id) = self { return id }
        return nil
    }
}

// Manages local MLX model downloads, disk storage, lazy loading into GPU memory, and idle unloading.
@Observable
@MainActor
final class MLXModelManager {
    private let settings: SettingsStore
    private let modelsRootURL: URL
    private let hubCache: HubCache

    private(set) var downloadStates: [String: ModelDownloadState] = [:]
    private(set) var runtimeState: ModelRuntimeState = .idle

    private var loadedContainer: ModelContainer?
    private var downloadTasks: [String: Task<Void, Never>] = [:]
    private var idleUnloadTask: Task<Void, Never>?

    init(settings: SettingsStore) {
        self.settings = settings
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let root = appSupport
            .appendingPathComponent("Pancake", isDirectory: true)
            .appendingPathComponent("Models", isDirectory: true)
        self.modelsRootURL = root
        self.hubCache = HubCache(cacheDirectory: root)

        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        refreshLocalStates()
    }

    func refreshLocalStates() {
        for model in settings.allModels {
            if downloadTasks[model.id] != nil { continue }
            downloadStates[model.id] = inspectLocalModelState(modelID: model.id)
        }
    }

    func state(for modelID: String) -> ModelDownloadState {
        downloadStates[modelID] ?? inspectLocalModelState(modelID: modelID)
    }

    func isDownloaded(_ modelID: String) -> Bool {
        state(for: modelID).isDownloaded
    }

    func localSnapshotDirectory(for modelID: String) -> URL? {
        guard let repoID = Repo.ID(rawValue: modelID) else { return nil }

        // Resolve via HuggingFace HubCache main ref first
        if let commitHash = hubCache.resolveRevision(repo: repoID, kind: .model, ref: "main") {
            let candidate = hubCache.snapshotsDirectory(repo: repoID, kind: .model)
                .appendingPathComponent(commitHash, isDirectory: true)
            if isValidModelSnapshot(at: candidate) {
                return candidate
            }
        }

        // Fallback: scan snapshots directory for any complete snapshot
        let snapshotsDir = hubCache.snapshotsDirectory(repo: repoID, kind: .model)
        if let subdirs = try? FileManager.default.contentsOfDirectory(
            at: snapshotsDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for dir in subdirs where isValidModelSnapshot(at: dir) {
                return dir
            }
        }

        return nil
    }

    // MARK: - Download & Delete

    func downloadModel(id modelID: String) {
        guard downloadTasks[modelID] == nil else { return }
        guard let repoID = Repo.ID(rawValue: modelID) else {
            downloadStates[modelID] = .failed("模型 ID 格式无效（需为 org/repo）")
            return
        }

        let endpoint = settings.effectiveHubEndpoint
        let cache = hubCache
        downloadStates[modelID] = .downloading(progress: 0)

        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let hub = HubClient(host: endpoint, cache: cache)
                _ = try await hub.downloadSnapshot(
                    of: repoID,
                    kind: .model,
                    revision: "main",
                    matching: [
                        "*.safetensors",
                        "*.json",
                        "*.jinja",
                        "tokenizer.model",
                        "*.tiktoken",
                        "*.txt"
                    ],
                    progressHandler: { @MainActor [weak self] progress in
                        guard let self, self.downloadTasks[modelID] != nil else { return }
                        let fraction = min(max(progress.fractionCompleted, 0), 1)
                        self.downloadStates[modelID] = .downloading(progress: fraction)
                    }
                )
                self.downloadTasks[modelID] = nil
                self.downloadStates[modelID] = self.inspectLocalModelState(modelID: modelID)
            } catch is CancellationError {
                self.downloadTasks[modelID] = nil
                self.downloadStates[modelID] = self.inspectLocalModelState(modelID: modelID)
            } catch {
                self.downloadTasks[modelID] = nil
                self.downloadStates[modelID] = .failed(error.localizedDescription)
            }
        }
        downloadTasks[modelID] = task
    }

    func cancelDownload(id modelID: String) {
        downloadTasks[modelID]?.cancel()
        downloadTasks[modelID] = nil
        downloadStates[modelID] = inspectLocalModelState(modelID: modelID)
    }

    func deleteModel(id modelID: String) {
        cancelDownload(id: modelID)
        if runtimeState.loadedModelID == modelID {
            unloadCurrentModel()
        }
        if let repoID = Repo.ID(rawValue: modelID) {
            try? FileManager.default.removeItem(at: hubCache.repoDirectory(repo: repoID, kind: .model))
            try? FileManager.default.removeItem(at: hubCache.metadataDirectory(repo: repoID, kind: .model))
        }
        let legacyDir = modelsRootURL.appendingPathComponent(
            modelID.replacingOccurrences(of: "/", with: "--"),
            isDirectory: true
        )
        try? FileManager.default.removeItem(at: legacyDir)
        downloadStates[modelID] = .notDownloaded
    }

    // MARK: - Lazy Load & Idle Auto-Unload

    func ensureLoaded(modelID: String) async throws -> ModelContainer {
        idleUnloadTask?.cancel()

        if let loadedContainer, runtimeState.loadedModelID == modelID {
            return loadedContainer
        }

        guard let snapshotDir = localSnapshotDirectory(for: modelID) else {
            throw TranslationError.localModelNotDownloaded(modelID)
        }

        // Release previously loaded model before loading a different one
        unloadCurrentModel()
        runtimeState = .loading(modelID: modelID)

        await ensureChatTemplateIfMissing(modelID: modelID, snapshotDir: snapshotDir)

        do {
            let container = try await LLMModelFactory.shared.loadContainer(
                from: snapshotDir,
                using: #huggingFaceTokenizerLoader()
            )
            self.loadedContainer = container
            self.runtimeState = .ready(modelID: modelID)
            return container
        } catch {
            self.runtimeState = .idle
            throw TranslationError.localModelFailed(error.localizedDescription)
        }
    }

    // Backfills chat_template.jinja for models (such as HY-MT1.5) downloaded before *.jinja was included.
    private func ensureChatTemplateIfMissing(modelID: String, snapshotDir: URL) async {
        let jinjaURL = snapshotDir.appendingPathComponent("chat_template.jinja")
        guard !FileManager.default.fileExists(atPath: jinjaURL.path) else { return }

        // Skip if tokenizer_config.json already carries a non-empty inline chat_template
        let tokenizerConfigURL = snapshotDir.appendingPathComponent("tokenizer_config.json")
        if let data = try? Data(contentsOf: tokenizerConfigURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let existing = json["chat_template"] as? String,
           !existing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return
        }

        // Try fetching chat_template.jinja from the configured Hub endpoint first
        let endpoint = settings.effectiveHubEndpoint
        if let fileURL = URL(string: "\(endpoint.absoluteString)/\(modelID)/raw/main/chat_template.jinja") {
            if let (data, response) = try? await URLSession.shared.data(from: fileURL),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               !data.isEmpty {
                try? data.write(to: jinjaURL, options: .atomic)
                return
            }
        }

        // Offline fallback for Tencent HY-MT1.5 models
        let lower = modelID.lowercased()
        if lower.contains("hy-mt") || lower.contains("hunyuan-mt") {
            let hunyuanTemplate = "{% if messages[0]['role'] == 'system' %}{% set loop_messages = messages[1:] %}{% set system_message = messages[0]['content'] %}<｜hy_begin▁of▁sentence｜>{{ system_message }}<｜hy_place▁holder▁no▁3｜>{% else %}{% set loop_messages = messages %}<｜hy_begin▁of▁sentence｜>{% endif %}{% for message in loop_messages %}{% if message['role'] == 'user' %}<｜hy_User｜>{{ message['content'] }}{% elif message['role'] == 'assistant' %}<｜hy_Assistant｜>{{ message['content'] }}<｜hy_place▁holder▁no▁2｜>{% endif %}{% endfor %}{% if add_generation_prompt %}<｜hy_Assistant｜>{% else %}<｜hy_place▁holder▁no▁8｜>{% endif %}"
            try? hunyuanTemplate.write(to: jinjaURL, atomically: true, encoding: .utf8)
        }
    }

    func markActivityCompleted() {
        scheduleIdleUnload()
    }

    func unloadCurrentModel() {
        idleUnloadTask?.cancel()
        idleUnloadTask = nil
        loadedContainer = nil
        runtimeState = .idle
        Memory.clearCache()
    }

    private func scheduleIdleUnload() {
        idleUnloadTask?.cancel()
        let minutes = settings.idleUnloadMinutes
        guard minutes > 0, loadedContainer != nil else { return }

        idleUnloadTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(minutes * 60))
                guard !Task.isCancelled else { return }
                self?.unloadCurrentModel()
            } catch {
                // Cancelled when a new request arrives
            }
        }
    }

    // MARK: - Disk Inspection

    private func inspectLocalModelState(modelID: String) -> ModelDownloadState {
        guard let repoID = Repo.ID(rawValue: modelID),
              localSnapshotDirectory(for: modelID) != nil else {
            return .notDownloaded
        }
        let repoDir = hubCache.repoDirectory(repo: repoID, kind: .model)
        let totalBytes = directorySize(at: repoDir)
        return .downloaded(sizeBytes: totalBytes)
    }

    private func isValidModelSnapshot(at dir: URL) -> Bool {
        let configFile = dir.appendingPathComponent("config.json")
        guard FileManager.default.fileExists(atPath: configFile.path) else {
            return false
        }
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return false
        }
        return contents.contains { $0.pathExtension == "safetensors" }
    }

    private func directorySize(at url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey]),
               values.isRegularFile == true,
               values.isSymbolicLink != true,
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}
