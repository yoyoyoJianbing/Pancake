import AppKit
import Carbon.HIToolbox
import SwiftUI

private enum SettingsTab: CaseIterable, Identifiable {
    case general
    case models
    case hotkeys

    var id: Self { self }

    var systemImage: String {
        switch self {
        case .general: "hexagon"
        case .models: "cpu"
        case .hotkeys: "command.square"
        }
    }

    func title(for lang: AppLanguage) -> String {
        switch self {
        case .general: L10n.text("通用", en: "General", language: lang)
        case .models: L10n.text("本地模型", en: "Models", language: lang)
        case .hotkeys: L10n.text("快捷键", en: "Shortcuts", language: lang)
        }
    }
}

// Calibrated Zinc + Warm Honey-Gold palette for the crisp macOS Settings window.
private enum SettingsPalette {
    static let headerBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.149, green: 0.149, blue: 0.157, alpha: 1.0) // #262628
            : NSColor(srgbRed: 0.976, green: 0.976, blue: 0.980, alpha: 1.0) // #F9F9FA
    })

    static let windowBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.114, green: 0.114, blue: 0.122, alpha: 1.0) // #1D1D1F
            : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)       // #FFFFFF
    })

    static let selectedTabFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.220, green: 0.220, blue: 0.232, alpha: 1.0) // #38383B
            : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)       // #FFFFFF
    })

    static let hoverTabFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.05)
            : NSColor(white: 0.0, alpha: 0.04)
    })

    static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.165, green: 0.165, blue: 0.176, alpha: 1.0) // #2A2A2D
            : NSColor(srgbRed: 0.962, green: 0.962, blue: 0.968, alpha: 1.0) // #F5F5F7
    })

    static let cardCanvas = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.145, green: 0.145, blue: 0.155, alpha: 1.0) // #252527
            : NSColor(srgbRed: 0.965, green: 0.965, blue: 0.972, alpha: 1.0) // #F6F6F8
    })

    static let cardMiniSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.205, green: 0.205, blue: 0.218, alpha: 1.0) // #343438
            : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    })

    static let controlOff = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.245, green: 0.245, blue: 0.260, alpha: 1.0)
            : NSColor(srgbRed: 0.895, green: 0.895, blue: 0.905, alpha: 1.0) // #E4E4E7
    })

    static let divider = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.085)
            : NSColor(white: 0.0, alpha: 0.075)
    })

    static let highlightRim = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.12)
            : NSColor(white: 0.0, alpha: 0.08)
    })

    static let inkPrimary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.945, green: 0.945, blue: 0.955, alpha: 1.0) // #F1F1F3
            : NSColor(srgbRed: 0.114, green: 0.114, blue: 0.122, alpha: 1.0) // #1D1D1F
    })

    static let inkSecondary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.60, green: 0.60, blue: 0.635, alpha: 1.0)
            : NSColor(srgbRed: 0.46, green: 0.46, blue: 0.49, alpha: 1.0)
    })

    static let honeyGold = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.941, green: 0.761, blue: 0.294, alpha: 1.0) // #F0C24B
            : NSColor(srgbRed: 0.910, green: 0.706, blue: 0.220, alpha: 1.0) // #E8B438
    })

    static let honeyGoldText = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.941, green: 0.761, blue: 0.294, alpha: 1.0)
            : NSColor(srgbRed: 0.788, green: 0.580, blue: 0.118, alpha: 1.0) // #C9941E
    })

    static let darkMark = Color(red: 0.114, green: 0.114, blue: 0.122)
}

struct SettingsView: View {
    static let windowWidth: CGFloat = 560
    static let maxWindowHeight: CGFloat = 640
    private static let fixedHeaderHeight: CGFloat = 84

    @Bindable var settings: SettingsStore
    @Bindable var modelManager: MLXModelManager
    @Bindable var updateService: UpdateService
    let onHotkeysChanged: () -> Void
    let onLanguageChanged: () -> Void
    let onContentHeightChanged: (CGFloat) -> Void

    @State private var selectedTab: SettingsTab = .general
    @State private var customModelInput = ""
    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled
    @State private var launchAtLoginError: String?
    @State private var hasAccessibility = TextSelectionGrabber.hasAccessibilityPermission
    @State private var measuredBodyHeight: CGFloat = 460

    private var lang: AppLanguage { settings.appLanguage }

    var body: some View {
        let maxBodyHeight = Self.maxWindowHeight - Self.fixedHeaderHeight
        let needsScroll = measuredBodyHeight > maxBodyHeight + 1

        VStack(spacing: 0) {
            // Fixed immovable top bar (title aligned with traffic lights + compact tabs)
            topHeaderChrome
            sectionDivider

            // Content fills remaining window height; scrolls ONLY when exceeding maxWindowHeight
            ScrollView(.vertical, showsIndicators: needsScroll) {
                VStack(alignment: .leading, spacing: 0) {
                    switch selectedTab {
                    case .general:
                        generalContent
                    case .models:
                        modelsContent
                    case .hotkeys:
                        hotkeysContent
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 22)
                .padding(.bottom, 26)
                .frame(width: Self.windowWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newBodyHeight in
                    measuredBodyHeight = newBodyHeight
                    onContentHeightChanged(min(Self.fixedHeaderHeight + newBodyHeight, Self.maxWindowHeight))
                }
                .id(selectedTab)
                .transition(.opacity)
            }
            .scrollDisabled(!needsScroll)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(SettingsPalette.windowBackground)
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(width: Self.windowWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(SettingsPalette.windowBackground)
        .onAppear {
            modelManager.refreshLocalStates()
            hasAccessibility = TextSelectionGrabber.hasAccessibilityPermission
            launchAtLogin = LaunchAtLoginManager.isEnabled
        }
    }

    // MARK: - Centered Titlebar + Compact Immovable Tab Strip

    private var topHeaderChrome: some View {
        VStack(spacing: 0) {
            // Vertically centered directly inside the 28pt macOS traffic light titlebar strip
            Text(L10n.text("设置", en: "Settings", language: lang))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SettingsPalette.inkPrimary.opacity(0.9))
                .frame(maxWidth: .infinity)
                .frame(height: 28)

            HStack(spacing: 8) {
                ForEach(SettingsTab.allCases) { tab in
                    SettingsTabTile(
                        title: tab.title(for: lang),
                        systemImage: tab.systemImage,
                        isSelected: tab == selectedTab
                    ) {
                        withAnimation(.easeOut(duration: 0.16)) {
                            selectedTab = tab
                        }
                    }
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 9)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.fixedHeaderHeight - 1, alignment: .top)
        .background(SettingsPalette.headerBackground)
    }

    private var sectionDivider: some View {
        Rectangle()
            .fill(SettingsPalette.divider)
            .frame(height: 1)
    }

    // MARK: - General Tab

    private var generalContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.text("默认翻译引擎", en: "Default Engine", language: lang))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SettingsPalette.inkPrimary)

                HStack(spacing: 14) {
                    enginePreviewCard(engine: .localMLX)
                    enginePreviewCard(engine: .google)
                }
            }

            sectionDivider

            VStack(spacing: 16) {
                formRow(L10n.text("界面语言", en: "Language", language: lang)) {
                    HStack(spacing: 16) {
                        ForEach(AppLanguage.allCases) { option in
                            HoneyRadioOption(
                                label: L10n.languageOptionName(option, lang: lang),
                                isSelected: settings.appLanguage == option
                            ) {
                                settings.appLanguage = option
                                onLanguageChanged()
                            }
                        }
                    }
                }

                formRow(L10n.text("英文发音", en: "Pronunciation", language: lang)) {
                    HStack(spacing: 16) {
                        ForEach(SpeechAccent.allCases) { accent in
                            HoneyRadioOption(
                                label: L10n.speechAccentName(accent, lang: lang),
                                isSelected: settings.speechAccent == accent
                            ) {
                                settings.speechAccent = accent
                            }
                        }
                    }
                }

                formRow(L10n.text("开机自启", en: "Startup", language: lang)) {
                    VStack(alignment: .leading, spacing: 4) {
                        HoneyCheckbox(
                            label: L10n.text(
                                "登录 macOS 时自动启动 Pancake",
                                en: "Launch Pancake at login",
                                language: lang
                            ),
                            isOn: $launchAtLogin
                        )
                        .onChange(of: launchAtLogin) { _, newValue in
                            do {
                                try LaunchAtLoginManager.setEnabled(newValue)
                                launchAtLoginError = nil
                            } catch {
                                launchAtLoginError = error.localizedDescription
                                launchAtLogin = LaunchAtLoginManager.isEnabled
                            }
                        }
                        if let launchAtLoginError {
                            Text(launchAtLoginError)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.red)
                        }
                    }
                }

                formRow(L10n.text("划词权限", en: "Accessibility", language: lang)) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(hasAccessibility ? Color.green : SettingsPalette.honeyGold)
                                .frame(width: 7, height: 7)
                            Text(
                                hasAccessibility
                                    ? L10n.text("已开启辅助功能权限", en: "Permission granted", language: lang)
                                    : L10n.text("尚未授予辅助功能权限", en: "Permission required", language: lang)
                            )
                            .font(.system(size: 13))
                            .foregroundStyle(SettingsPalette.inkPrimary)

                            Spacer()

                            Button(
                                hasAccessibility
                                    ? L10n.text("刷新", en: "Refresh", language: lang)
                                    : L10n.text("前往授权", en: "Open Settings", language: lang)
                            ) {
                                if !hasAccessibility {
                                    TextSelectionGrabber.openAccessibilitySettings()
                                }
                                hasAccessibility = TextSelectionGrabber.hasAccessibilityPermission
                            }
                            .buttonStyle(CrispOutlineButtonStyle())
                        }

                        Text(L10n.text(
                            "用于在其他软件中选中文字后通过快捷键直接抓取文本并弹窗翻译。",
                            en: "Allows Pancake to capture selected text from other apps with your shortcut.",
                            language: lang
                        ))
                        .font(.system(size: 11.5))
                        .foregroundStyle(SettingsPalette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            sectionDivider

            formRow(L10n.text("内存释放", en: "Memory", language: lang)) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 14) {
                        HoneyRadioOption(
                            label: L10n.text("5 分钟", en: "5 min", language: lang),
                            isSelected: settings.idleUnloadMinutes == 5
                        ) { settings.idleUnloadMinutes = 5 }

                        HoneyRadioOption(
                            label: L10n.text("10 分钟", en: "10 min", language: lang),
                            isSelected: settings.idleUnloadMinutes == 10
                        ) { settings.idleUnloadMinutes = 10 }

                        HoneyRadioOption(
                            label: L10n.text("30 分钟", en: "30 min", language: lang),
                            isSelected: settings.idleUnloadMinutes == 30
                        ) { settings.idleUnloadMinutes = 30 }

                        HoneyRadioOption(
                            label: L10n.text("常驻", en: "Keep loaded", language: lang),
                            isSelected: settings.idleUnloadMinutes == 0
                        ) { settings.idleUnloadMinutes = 0 }
                    }

                    Text(L10n.text(
                        "本地模型按需懒加载，连续翻译零等待；空闲达到设定时长后自动释放统一内存。",
                        en: "Models load on demand and unload automatically after idling to free unified memory.",
                        language: lang
                    ))
                    .font(.system(size: 11.5))
                    .foregroundStyle(SettingsPalette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            sectionDivider

            updatesSection
        }
    }

    private var updatesSection: some View {
        formRow(L10n.text("软件更新", en: "Updates", language: lang)) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text("v\(updateService.currentVersion)")
                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(SettingsPalette.inkPrimary)

                    updateStatusBadge

                    Spacer()

                    updatePrimaryAction
                }

                if case .downloading(let progress, _) = updateService.state {
                    HStack(spacing: 8) {
                        HoneyProgressBar(progress: progress)
                        Text("\(Int(progress * 100))%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                } else if case .available(let release) = updateService.state {
                    HStack(spacing: 10) {
                        Text(L10n.text(
                            "发现新版本 \(release.tagName)",
                            en: "Version \(release.tagName) is available",
                            language: lang
                        ))
                        .font(.system(size: 12))
                        .foregroundStyle(SettingsPalette.honeyGoldText)

                        Button(L10n.text("查看更新日志", en: "Release Notes", language: lang)) {
                            NSWorkspace.shared.open(release.releasePageURL)
                        }
                        .font(.system(size: 11.5))
                        .foregroundStyle(SettingsPalette.inkSecondary)
                        .buttonStyle(.plain)
                    }
                } else if case .failed(let message) = updateService.state {
                    Text(message)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var updateStatusBadge: some View {
        switch updateService.state {
        case .checking:
            Text(L10n.text("检查中…", en: "Checking…", language: lang))
                .font(.system(size: 11.5))
                .foregroundStyle(SettingsPalette.inkSecondary)
        case .upToDate:
            Text(L10n.text("已是最新版本", en: "Up to date", language: lang))
                .font(.system(size: 11.5))
                .foregroundStyle(.green)
        case .installing:
            Text(L10n.text("正在安装并重启…", en: "Installing & relaunching…", language: lang))
                .font(.system(size: 11.5))
                .foregroundStyle(SettingsPalette.honeyGoldText)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var updatePrimaryAction: some View {
        switch updateService.state {
        case .available(let release):
            Button(L10n.text("下载并更新", en: "Download & Install", language: lang)) {
                updateService.downloadAndInstall(release, language: lang)
            }
            .buttonStyle(HoneyPrimaryButtonStyle())

        case .downloading:
            Button(L10n.text("取消", en: "Cancel", language: lang)) {
                updateService.cancel()
            }
            .buttonStyle(CrispOutlineButtonStyle())

        case .checking, .installing:
            EmptyView()

        case .idle, .upToDate, .failed:
            Button(L10n.text("检查更新", en: "Check for Updates", language: lang)) {
                updateService.checkForUpdates(language: lang)
            }
            .buttonStyle(CrispOutlineButtonStyle())
        }
    }

    private func enginePreviewCard(engine: TranslationEngine) -> some View {
        let isSelected = settings.defaultEngine == engine
        return Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                settings.defaultEngine = engine
            }
        } label: {
            VStack(spacing: 8) {
                // Miniature schematic UI card echoing native macOS visual pickers
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(SettingsPalette.cardCanvas)
                        .frame(height: 76)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: engine.systemImage)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(isSelected ? SettingsPalette.honeyGoldText : SettingsPalette.inkSecondary)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(isSelected ? SettingsPalette.honeyGold.opacity(0.6) : SettingsPalette.controlOff)
                                .frame(width: 44, height: 4)
                            Spacer()
                            Circle()
                                .fill(isSelected ? SettingsPalette.honeyGold : SettingsPalette.controlOff)
                                .frame(width: 5, height: 5)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(SettingsPalette.inkPrimary.opacity(isSelected ? 0.26 : 0.14))
                                .frame(width: 112, height: 4.5)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(SettingsPalette.inkPrimary.opacity(isSelected ? 0.16 : 0.09))
                                .frame(width: 78, height: 4.5)
                        }
                    }
                    .padding(10)
                    .background(SettingsPalette.cardMiniSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(SettingsPalette.divider, lineWidth: 0.5)
                    )
                    .padding(10)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isSelected ? SettingsPalette.honeyGold : SettingsPalette.divider,
                            lineWidth: isSelected ? 1.75 : 0.75
                        )
                )

                VStack(spacing: 2) {
                    Text(L10n.engineName(engine, lang: lang))
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(SettingsPalette.inkPrimary)
                    Text(L10n.engineSubtitle(engine, lang: lang))
                        .font(.system(size: 11))
                        .foregroundStyle(SettingsPalette.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Local Models Tab

    private var modelsContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 14) {
                formRow(L10n.text("运行状态", en: "Status", language: lang)) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(runtimeDotColor)
                            .frame(width: 7, height: 7)
                        Text(runtimeStatusLabel)
                            .font(.system(size: 13))
                            .foregroundStyle(SettingsPalette.inkPrimary)
                        Spacer()
                        if modelManager.runtimeState != .idle {
                            Button(L10n.text("释放内存", en: "Unload", language: lang)) {
                                modelManager.unloadCurrentModel()
                            }
                            .buttonStyle(CrispOutlineButtonStyle())
                        }
                    }
                }

                formRow(L10n.text("下载源", en: "Mirror", language: lang)) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 14) {
                            ForEach(HuggingFaceMirror.allCases) { item in
                                HoneyRadioOption(
                                    label: L10n.mirrorShortName(item, lang: lang),
                                    isSelected: settings.mirror == item
                                ) {
                                    settings.mirror = item
                                }
                            }
                        }

                        if settings.mirror == .custom {
                            TextField("https://hf-mirror.com", text: $settings.customMirrorURL)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5, design: .monospaced))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(SettingsPalette.subtleSurface, in: RoundedRectangle(cornerRadius: 7))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(SettingsPalette.divider, lineWidth: 0.75)
                                )
                        }
                    }
                }
            }

            sectionDivider

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.text("可用本地模型", en: "Available Models", language: lang))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SettingsPalette.inkPrimary)
                    .padding(.bottom, 6)

                ForEach(settings.allModels) { model in
                    modelRow(model)
                    if model.id != settings.allModels.last?.id {
                        sectionDivider
                    }
                }
            }

            sectionDivider

            formRow(L10n.text("自定义模型", en: "Custom Repo", language: lang)) {
                HStack(spacing: 8) {
                    TextField(
                        L10n.text(
                            "例如 mlx-community/Qwen3-1.7B-4bit",
                            en: "e.g. mlx-community/Qwen3-1.7B-4bit",
                            language: lang
                        ),
                        text: $customModelInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(SettingsPalette.subtleSurface, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(SettingsPalette.divider, lineWidth: 0.75)
                    )

                    Button(L10n.text("添加", en: "Add", language: lang)) {
                        settings.addCustomModel(id: customModelInput)
                        customModelInput = ""
                        modelManager.refreshLocalStates()
                    }
                    .buttonStyle(CrispOutlineButtonStyle())
                    .disabled(!customModelInput.contains("/"))
                }
            }
        }
    }

    private func modelRow(_ model: LocalModelPreset) -> some View {
        let downloadState = modelManager.state(for: model.id)
        let isSelected = settings.selectedModelID == model.id

        return HStack(alignment: .center, spacing: 12) {
            if downloadState.isDownloaded {
                HoneyRadioDot(isSelected: isSelected)
                    .onTapGesture {
                        settings.selectedModelID = model.id
                    }
            } else {
                Circle()
                    .strokeBorder(SettingsPalette.divider, lineWidth: 1)
                    .frame(width: 16, height: 16)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(model.name)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(SettingsPalette.inkPrimary)

                    Text(L10n.modelTier(model, lang: lang))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(SettingsPalette.honeyGoldText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(SettingsPalette.honeyGold.opacity(0.15), in: Capsule())

                    Text(L10n.modelSize(model, lang: lang))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettingsPalette.inkSecondary)
                }

                Text(L10n.modelSummary(model, lang: lang))
                    .font(.system(size: 11.5))
                    .foregroundStyle(SettingsPalette.inkSecondary)
                    .lineLimit(2)

                if case .downloading(let progress) = downloadState {
                    HStack(spacing: 8) {
                        HoneyProgressBar(progress: progress)
                        Text("\(Int(progress * 100))%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                    .padding(.top, 4)
                } else if case .downloaded(let sizeBytes) = downloadState {
                    let sizeText = ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
                    Text(L10n.text("已就绪 · \(sizeText)", en: "Installed · \(sizeText)", language: lang))
                        .font(.system(size: 11))
                        .foregroundStyle(.green)
                } else if case .failed(let reason) = downloadState {
                    Text(L10n.text("下载失败：\(reason)", en: "Download failed: \(reason)", language: lang))
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                switch downloadState {
                case .notDownloaded, .failed:
                    Button(L10n.text("下载", en: "Download", language: lang)) {
                        modelManager.downloadModel(id: model.id)
                    }
                    .buttonStyle(HoneyPrimaryButtonStyle())

                case .downloading:
                    Button(L10n.text("取消", en: "Cancel", language: lang)) {
                        modelManager.cancelDownload(id: model.id)
                    }
                    .buttonStyle(CrispOutlineButtonStyle())

                case .downloaded:
                    if !isSelected {
                        Button(L10n.text("使用", en: "Use", language: lang)) {
                            settings.selectedModelID = model.id
                        }
                        .buttonStyle(CrispOutlineButtonStyle())
                    }

                    Button {
                        modelManager.deleteModel(id: model.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .help(L10n.text("删除本地模型文件", en: "Delete local model files", language: lang))
                }

                if model.isCustom && !downloadState.isDownloading {
                    Button {
                        modelManager.deleteModel(id: model.id)
                        settings.removeCustomModel(id: model.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .help(L10n.text("从列表移除", en: "Remove from list", language: lang))
                }
            }
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .onTapGesture {
            if downloadState.isDownloaded {
                settings.selectedModelID = model.id
            }
        }
    }

    // MARK: - Hotkeys Tab

    private var hotkeysContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            formRow(L10n.text("呼出翻译面板", en: "Toggle Pancake", language: lang)) {
                VStack(alignment: .leading, spacing: 6) {
                    ShortcutRecorderButton(shortcut: $settings.togglePanelShortcut, language: lang) {
                        onHotkeysChanged()
                    }
                    Text(L10n.text(
                        "随时在任意桌面或全屏应用中快速呼出 / 隐藏 Pancake。",
                        en: "Show or hide the Pancake panel from anywhere on your Mac.",
                        language: lang
                    ))
                    .font(.system(size: 11.5))
                    .foregroundStyle(SettingsPalette.inkSecondary)
                }
            }

            sectionDivider

            formRow(L10n.text("全局划词翻译", en: "Translate Selection", language: lang)) {
                VStack(alignment: .leading, spacing: 6) {
                    ShortcutRecorderButton(shortcut: $settings.selectionTranslateShortcut, language: lang) {
                        onHotkeysChanged()
                    }
                    Text(L10n.text(
                        "在浏览器、PDF 或编辑器中选中文字后按下，自动取词并弹出翻译结果。",
                        en: "Highlight text in any app and press this shortcut to translate it immediately.",
                        language: lang
                    ))
                    .font(.system(size: 11.5))
                    .foregroundStyle(SettingsPalette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Helpers

    private func formRow<Content: View>(
        _ label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text(label)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(SettingsPalette.inkPrimary)
                .frame(width: 112, alignment: .trailing)
                .padding(.top, 2)

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var runtimeDotColor: Color {
        switch modelManager.runtimeState {
        case .ready: .green
        case .loading: SettingsPalette.honeyGold
        case .idle: SettingsPalette.controlOff
        }
    }

    private var runtimeStatusLabel: String {
        switch modelManager.runtimeState {
        case .idle:
            return L10n.text("空闲（未占用内存）", en: "Idle (0 MB in memory)", language: lang)
        case .loading(let id):
            let name = id.components(separatedBy: "/").last ?? id
            return L10n.text("正在加载 \(name)…", en: "Loading \(name)…", language: lang)
        case .ready(let id):
            let name = id.components(separatedBy: "/").last ?? id
            return L10n.text("已加载 \(name)", en: "Loaded · \(name)", language: lang)
        }
    }
}

// MARK: - Tactile Settings Controls

private struct SettingsTabTile: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .light))
                    .foregroundStyle(
                        isSelected
                            ? SettingsPalette.honeyGoldText
                            : (isHovering ? SettingsPalette.inkPrimary : SettingsPalette.inkSecondary)
                    )
                    .frame(height: 19)

                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(
                        isSelected
                            ? SettingsPalette.honeyGoldText
                            : (isHovering ? SettingsPalette.inkPrimary : SettingsPalette.inkSecondary)
                    )
            }
            .frame(width: 68, height: 44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(SettingsPalette.selectedTabFill)
                        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(SettingsPalette.highlightRim, lineWidth: 0.75)
                        )
                } else if isHovering {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(SettingsPalette.hoverTabFill)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}

private struct HoneyCheckbox: View {
    let label: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.14)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isOn ? SettingsPalette.honeyGold : SettingsPalette.controlOff)
                        .frame(width: 16, height: 16)

                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(SettingsPalette.darkMark)
                    }
                }
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(SettingsPalette.inkPrimary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct HoneyRadioOption: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                HoneyRadioDot(isSelected: isSelected)
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(SettingsPalette.inkPrimary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct HoneyRadioDot: View {
    let isSelected: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isSelected ? SettingsPalette.honeyGold : SettingsPalette.controlOff)
                .frame(width: 16, height: 16)

            if isSelected {
                Circle()
                    .fill(SettingsPalette.darkMark)
                    .frame(width: 5, height: 5)
            }
        }
    }
}

private struct HoneyProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(SettingsPalette.controlOff)
                Capsule()
                    .fill(SettingsPalette.honeyGold)
                    .frame(width: max(6, geo.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: 5)
    }
}

private struct CrispOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(SettingsPalette.inkPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(SettingsPalette.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(SettingsPalette.divider, lineWidth: 0.75)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
    }
}

private struct HoneyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SettingsPalette.darkMark)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(SettingsPalette.honeyGold, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
    }
}

// Captures a single modifier+key combination for global hotkey customization.
struct ShortcutRecorderButton: View {
    @Binding var shortcut: HotkeyShortcut
    let language: AppLanguage
    let onChanged: () -> Void

    @State private var isRecording = false
    @State private var eventMonitor: Any?

    var body: some View {
        Button {
            toggleRecording()
        } label: {
            Text(
                isRecording
                    ? L10n.text("请按下快捷键…", en: "Press shortcut…", language: language)
                    : shortcut.displayString
            )
            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
            .foregroundStyle(isRecording ? SettingsPalette.honeyGoldText : SettingsPalette.inkPrimary)
            .frame(minWidth: 128)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(SettingsPalette.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isRecording ? SettingsPalette.honeyGold : SettingsPalette.divider,
                        lineWidth: isRecording ? 1.5 : 0.75
                    )
            )
        }
        .buttonStyle(.plain)
        .onDisappear {
            stopRecording()
        }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
            return
        }
        isRecording = true
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }
            let carbonMods = Self.carbonModifiers(from: event.modifierFlags)
            guard carbonMods != 0 else { return nil }
            shortcut = HotkeyShortcut(keyCode: UInt32(event.keyCode), carbonModifiers: carbonMods)
            stopRecording()
            onChanged()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
    }

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }
}
