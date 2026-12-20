import AppKit
import Observation
import SwiftData
import SwiftUI

// Application root state owning core services, panel controller, settings window, and hotkeys.
@Observable
@MainActor
final class AppState {
    let settings: SettingsStore
    let modelManager: MLXModelManager
    let speechService: SpeechService
    let coordinator: TranslationCoordinator
    let panelController: FloatingPanelController
    let hotkeyManager: HotkeyManager
    let modelContainer: ModelContainer

    private var settingsWindow: NSWindow?

    var isPanelPinned: Bool = false {
        didSet {
            panelController.isPinned = isPanelPinned
        }
    }

    init() {
        let settings = SettingsStore()
        let modelManager = MLXModelManager(settings: settings)
        let speechService = SpeechService()
        let coordinator = TranslationCoordinator(
            settings: settings,
            modelManager: modelManager,
            speechService: speechService
        )
        let panelController = FloatingPanelController()
        let hotkeyManager = HotkeyManager()

        let schema = Schema([TranslationRecord.self, VocabEntry.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        let container: ModelContainer
        if let persistent = try? ModelContainer(for: schema, configurations: [config]) {
            container = persistent
        } else {
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            container = try! ModelContainer(for: schema, configurations: [fallback])
        }

        self.settings = settings
        self.modelManager = modelManager
        self.speechService = speechService
        self.coordinator = coordinator
        self.panelController = panelController
        self.hotkeyManager = hotkeyManager
        self.modelContainer = container

        coordinator.attachModelContext(container.mainContext)
    }

    func start() {
        let rootView = PanelRootContainerView(appState: self)
            .modelContainer(modelContainer)

        panelController.onOpenSettings = { [weak self] in
            self?.openSettingsWindow()
        }
        panelController.onQuit = {
            NSApp.terminate(nil)
        }
        panelController.setup(rootView: rootView)

        registerHotkeys()
    }

    func registerHotkeys() {
        hotkeyManager.configure(
            togglePanel: settings.togglePanelShortcut,
            translateSelection: settings.selectionTranslateShortcut
        ) { [weak self] action in
            self?.handleHotkey(action)
        }
    }

    func openSettingsWindow() {
        if let settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            settingsWindow.makeKeyAndOrderFront(nil)
            return
        }

        let settingsView = SettingsView(
            settings: settings,
            modelManager: modelManager,
            onHotkeysChanged: { [weak self] in
                self?.registerHotkeys()
            }
        )
        let hostingController = NSHostingController(rootView: settingsView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "设置"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.center()

        self.settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func handleHotkey(_ action: HotkeyAction) {
        switch action {
        case .togglePanel:
            panelController.toggleFromHotkey()

        case .translateSelection:
            Task { @MainActor in
                let selectedText = await TextSelectionGrabber.grabSelectedText()
                panelController.show(placement: .nearCursorOrLast)
                if let selectedText, !selectedText.isEmpty {
                    coordinator.translate(text: selectedText)
                }
            }
        }
    }
}

private struct PanelRootContainerView: View {
    @Bindable var appState: AppState

    var body: some View {
        TranslatorPanelView(
            coordinator: appState.coordinator,
            isPinned: appState.isPanelPinned,
            onTogglePin: {
                appState.isPanelPinned.toggle()
            },
            onOpenSettings: {
                appState.openSettingsWindow()
            },
            onHeightChange: { newHeight in
                appState.panelController.updateContentHeight(newHeight)
            }
        )
    }
}
