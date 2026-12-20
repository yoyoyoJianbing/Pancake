import AppKit
import Observation
import SwiftData
import SwiftUI

// Application root state owning core services, panel controller, settings window, updater, and hotkeys.
@Observable
@MainActor
final class AppState {
    let settings: SettingsStore
    let modelManager: MLXModelManager
    let speechService: SpeechService
    let updateService: UpdateService
    let coordinator: TranslationCoordinator
    let panelController: FloatingPanelController
    let hotkeyManager: HotkeyManager
    let modelContainer: ModelContainer

    private var settingsWindow: NSWindow?
    private var pendingSettingsHeightWork: DispatchWorkItem?
    private var desiredSettingsHeight: CGFloat = 556
    private var lastAppliedSettingsHeight: CGFloat = 556

    var isPanelPinned: Bool = false {
        didSet {
            panelController.isPinned = isPanelPinned
        }
    }

    init() {
        let settings = SettingsStore()
        let modelManager = MLXModelManager(settings: settings)
        let speechService = SpeechService(settings: settings)
        let updateService = UpdateService()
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
        self.updateService = updateService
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
        panelController.onCheckForUpdates = { [weak self] in
            guard let self else { return }
            self.openSettingsWindow()
            self.updateService.checkForUpdates(language: self.settings.appLanguage)
        }
        panelController.onQuit = {
            NSApp.terminate(nil)
        }
        panelController.setup(rootView: rootView)
        panelController.updateMenuLanguage(settings.appLanguage)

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

    func applyLanguageChange() {
        panelController.updateMenuLanguage(settings.appLanguage)
        settingsWindow?.title = L10n.text("设置", en: "Settings", language: settings.appLanguage)
    }

    func openSettingsWindow() {
        if let settingsWindow {
            settingsWindow.title = L10n.text("设置", en: "Settings", language: settings.appLanguage)
            NSApp.activate(ignoringOtherApps: true)
            settingsWindow.makeKeyAndOrderFront(nil)
            return
        }

        let settingsView = SettingsView(
            settings: settings,
            modelManager: modelManager,
            updateService: updateService,
            onHotkeysChanged: { [weak self] in
                self?.registerHotkeys()
            },
            onLanguageChanged: { [weak self] in
                self?.applyLanguageChange()
            },
            onContentHeightChanged: { [weak self] newHeight in
                self?.updateSettingsWindowHeight(newHeight)
            }
        )
        let initialRect = NSRect(x: 0, y: 0, width: SettingsView.windowWidth, height: desiredSettingsHeight)
        let containerView = TopPinnedContainerView(frame: initialRect)
        containerView.autoresizingMask = [.width, .height]

        let hostingView = NSHostingView(rootView: settingsView)
        hostingView.sizingOptions = []
        hostingView.safeAreaRegions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: containerView.topAnchor),
            hostingView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            hostingView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])

        let window = NSWindow(
            contentRect: initialRect,
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        // Hide system left-aligned title so SettingsView renders a centered title aligned with traffic lights
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.contentView = containerView
        window.center()

        self.settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func updateSettingsWindowHeight(_ rawHeight: CGFloat) {
        let targetHeight = min(max(ceil(rawHeight), 200), SettingsView.maxWindowHeight)
        desiredSettingsHeight = targetHeight

        pendingSettingsHeightWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let window = self.settingsWindow else { return }
            guard abs(self.lastAppliedSettingsHeight - targetHeight) > 0.5
                    || abs(window.frame.height - targetHeight) > 0.5 else {
                return
            }
            self.lastAppliedSettingsHeight = targetHeight

            let current = window.frame
            let lockedTopY = current.maxY
            let nextFrame = NSRect(
                x: current.origin.x,
                y: lockedTopY - targetHeight,
                width: SettingsView.windowWidth,
                height: targetHeight
            )
            if window.isVisible {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.22
                    context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                    context.allowsImplicitAnimation = true
                    window.animator().setFrame(nextFrame, display: true)
                }
            } else {
                window.setFrame(nextFrame, display: true)
            }
        }
        pendingSettingsHeightWork = work
        DispatchQueue.main.async(execute: work)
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
