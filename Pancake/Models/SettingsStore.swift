import Foundation
import Observation

@Observable
@MainActor
final class SettingsStore {
    private let defaults: UserDefaults

    private enum Key {
        static let defaultEngine = "pancake.defaultEngine"
        static let translationStyle = "pancake.translationStyle"
        static let selectedModelID = "pancake.selectedModelID"
        static let customModelIDs = "pancake.customModelIDs"
        static let mirror = "pancake.mirror"
        static let customMirrorURL = "pancake.customMirrorURL"
        static let idleUnloadMinutes = "pancake.idleUnloadMinutes"
        static let togglePanelShortcut = "pancake.togglePanelShortcut"
        static let selectionTranslateShortcut = "pancake.selectionTranslateShortcut"
        static let appLanguage = "pancake.appLanguage"
        static let speechAccent = "pancake.speechAccent"
    }

    var appLanguage: AppLanguage {
        didSet { defaults.set(appLanguage.rawValue, forKey: Key.appLanguage) }
    }

    var speechAccent: SpeechAccent {
        didSet { defaults.set(speechAccent.rawValue, forKey: Key.speechAccent) }
    }

    var defaultEngine: TranslationEngine {
        didSet { defaults.set(defaultEngine.rawValue, forKey: Key.defaultEngine) }
    }

    var translationStyle: TranslationStyle {
        didSet { defaults.set(translationStyle.rawValue, forKey: Key.translationStyle) }
    }

    var selectedModelID: String {
        didSet { defaults.set(selectedModelID, forKey: Key.selectedModelID) }
    }

    var customModelIDs: [String] {
        didSet { defaults.set(customModelIDs, forKey: Key.customModelIDs) }
    }

    var mirror: HuggingFaceMirror {
        didSet { defaults.set(mirror.rawValue, forKey: Key.mirror) }
    }

    var customMirrorURL: String {
        didSet { defaults.set(customMirrorURL, forKey: Key.customMirrorURL) }
    }

    var idleUnloadMinutes: Int {
        didSet { defaults.set(idleUnloadMinutes, forKey: Key.idleUnloadMinutes) }
    }

    var togglePanelShortcut: HotkeyShortcut {
        didSet { saveCodable(togglePanelShortcut, forKey: Key.togglePanelShortcut) }
    }

    var selectionTranslateShortcut: HotkeyShortcut {
        didSet { saveCodable(selectionTranslateShortcut, forKey: Key.selectionTranslateShortcut) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        self.defaultEngine = TranslationEngine(
            rawValue: defaults.string(forKey: Key.defaultEngine) ?? ""
        ) ?? .google

        self.translationStyle = TranslationStyle(
            rawValue: defaults.string(forKey: Key.translationStyle) ?? ""
        ) ?? .accurate

        self.selectedModelID = defaults.string(forKey: Key.selectedModelID)
            ?? LocalModelPreset.recommendedDefaultID

        self.customModelIDs = defaults.stringArray(forKey: Key.customModelIDs) ?? []

        self.mirror = HuggingFaceMirror(
            rawValue: defaults.string(forKey: Key.mirror) ?? ""
        ) ?? .official

        self.customMirrorURL = defaults.string(forKey: Key.customMirrorURL)
            ?? HuggingFaceMirror.hfMirror.defaultURLString

        if defaults.object(forKey: Key.idleUnloadMinutes) != nil {
            self.idleUnloadMinutes = defaults.integer(forKey: Key.idleUnloadMinutes)
        } else {
            self.idleUnloadMinutes = 10
        }

        self.togglePanelShortcut = Self.loadCodable(
            HotkeyShortcut.self,
            from: defaults,
            forKey: Key.togglePanelShortcut
        ) ?? .defaultTogglePanel

        self.selectionTranslateShortcut = Self.loadCodable(
            HotkeyShortcut.self,
            from: defaults,
            forKey: Key.selectionTranslateShortcut
        ) ?? .defaultSelectionTranslate

        self.appLanguage = AppLanguage(
            rawValue: defaults.string(forKey: Key.appLanguage) ?? ""
        ) ?? .system

        self.speechAccent = SpeechAccent(
            rawValue: defaults.string(forKey: Key.speechAccent) ?? ""
        ) ?? .us
    }

    var allModels: [LocalModelPreset] {
        let builtInIDs = Set(LocalModelPreset.defaults.map(\.id))
        let customPresets = customModelIDs
            .filter { !builtInIDs.contains($0) }
            .map { id in
                LocalModelPreset(
                    id: id,
                    name: id.components(separatedBy: "/").last ?? id,
                    tierLabel: "自定义",
                    sizeDescription: "按模型而定",
                    summary: id,
                    isCustom: true
                )
            }
        return LocalModelPreset.defaults + customPresets
    }

    var effectiveHubEndpoint: URL {
        let rawString: String
        switch mirror {
        case .official:
            rawString = HuggingFaceMirror.official.defaultURLString
        case .hfMirror:
            rawString = HuggingFaceMirror.hfMirror.defaultURLString
        case .custom:
            let trimmed = customMirrorURL.trimmingCharacters(in: .whitespacesAndNewlines)
            rawString = trimmed.isEmpty ? HuggingFaceMirror.official.defaultURLString : trimmed
        }
        return URL(string: rawString) ?? URL(string: "https://huggingface.co")!
    }

    func addCustomModel(id rawID: String) {
        let trimmed = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.contains("/") else { return }
        let existingIDs = Set(allModels.map(\.id))
        guard !existingIDs.contains(trimmed) else { return }
        customModelIDs.append(trimmed)
    }

    func removeCustomModel(id: String) {
        customModelIDs.removeAll { $0 == id }
        if selectedModelID == id {
            selectedModelID = LocalModelPreset.recommendedDefaultID
        }
    }

    private func saveCodable<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private static func loadCodable<T: Decodable>(
        _ type: T.Type,
        from defaults: UserDefaults,
        forKey key: String
    ) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
