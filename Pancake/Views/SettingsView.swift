import AppKit
import Carbon.HIToolbox
import SwiftUI

private enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "通用"
    case models = "本地模型"
    case hotkeys = "快捷键"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .general: "hexagon"
        case .models: "cpu"
        case .hotkeys: "command.square"
        }
    }
}

// Calibrated Shottr-inspired palette for the crisp macOS Settings window.
private enum SettingsPalette {
    static let windowBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.118, green: 0.118, blue: 0.125, alpha: 1.0) // #1E1E20
            : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)       // #FFFFFF
    })

    static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.165, green: 0.165, blue: 0.176, alpha: 1.0) // #2A2A2D
            : NSColor(srgbRed: 0.965, green: 0.965, blue: 0.970, alpha: 1.0) // #F6F6F7
    })

    static let controlOff = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.24, green: 0.24, blue: 0.26, alpha: 1.0)
            : NSColor(srgbRed: 0.90, green: 0.90, blue: 0.91, alpha: 1.0)     // #E6E6E8
    })

    static let divider = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.10)
            : NSColor(white: 0.0, alpha: 0.08)
    })

    static let inkPrimary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.94, green: 0.94, blue: 0.95, alpha: 1.0)
            : NSColor(srgbRed: 0.114, green: 0.114, blue: 0.122, alpha: 1.0) // #1D1D1F
    })

    static let inkSecondary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.62, green: 0.62, blue: 0.65, alpha: 1.0)
            : NSColor(srgbRed: 0.48, green: 0.48, blue: 0.50, alpha: 1.0)     // #7A7A80
    })

    // Warm honey-gold accent used with restraint on active tabs, radios, checkboxes, and borders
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
    @Bindable var settings: SettingsStore
    @Bindable var modelManager: MLXModelManager
    let onHotkeysChanged: () -> Void

    @State private var selectedTab: SettingsTab = .general
    @State private var customModelInput = ""
    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled
    @State private var launchAtLoginError: String?
    @State private var hasAccessibility = TextSelectionGrabber.hasAccessibilityPermission

    var body: some View {
        VStack(spacing: 0) {
            topTabBar
            sectionDivider

            ScrollView(.vertical, showsIndicators: true) {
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
                .padding(.vertical, 24)
            }
        }
        .frame(width: 560, height: 540)
        .background(SettingsPalette.windowBackground)
        .onAppear {
            modelManager.refreshLocalStates()
            hasAccessibility = TextSelectionGrabber.hasAccessibilityPermission
            launchAtLogin = LaunchAtLoginManager.isEnabled
        }
    }

    // MARK: - Top Icon Tab Bar (Shottr-style)

    private var topTabBar: some View {
        HStack(spacing: 14) {
            ForEach(SettingsTab.allCases) { tab in
                let isSelected = tab == selectedTab
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(isSelected ? SettingsPalette.honeyGoldText : SettingsPalette.inkSecondary)
                            .frame(height: 22)

                        Text(tab.rawValue)
                            .font(.system(size: 11.5, weight: isSelected ? .medium : .regular))
                            .foregroundStyle(isSelected ? SettingsPalette.honeyGoldText : SettingsPalette.inkSecondary)
                    }
                    .frame(width: 76, height: 54)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(SettingsPalette.windowBackground)
                                .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(SettingsPalette.divider, lineWidth: 0.75)
                                )
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 32)
        .padding(.bottom, 12)
    }

    private var sectionDivider: some View {
        Rectangle()
            .fill(SettingsPalette.divider)
            .frame(height: 0.75)
    }

    // MARK: - General Tab

    private var generalContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            // Visual selector cards for default translation engine
            VStack(alignment: .leading, spacing: 12) {
                Text("默认翻译引擎")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(SettingsPalette.inkPrimary)

                HStack(spacing: 14) {
                    enginePreviewCard(
                        engine: .localMLX,
                        subtitle: "离线私密 · 语境更准",
                        icon: "cpu"
                    )
                    enginePreviewCard(
                        engine: .google,
                        subtitle: "零内存 · 秒级响应",
                        icon: "globe"
                    )
                }
            }

            sectionDivider

            // Classic Mac right-aligned label form
            VStack(spacing: 16) {
                formRow("开机自启") {
                    VStack(alignment: .leading, spacing: 4) {
                        HoneyCheckbox(label: "登录 macOS 时自动启动 Pancake", isOn: $launchAtLogin)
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

                formRow("划词权限") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(hasAccessibility ? Color.green : SettingsPalette.honeyGold)
                                .frame(width: 7, height: 7)
                            Text(hasAccessibility ? "已开启辅助功能权限" : "尚未授予辅助功能权限")
                                .font(.system(size: 13))
                                .foregroundStyle(SettingsPalette.inkPrimary)

                            Spacer()

                            Button(hasAccessibility ? "刷新" : "前往授权") {
                                if !hasAccessibility {
                                    TextSelectionGrabber.openAccessibilitySettings()
                                }
                                hasAccessibility = TextSelectionGrabber.hasAccessibilityPermission
                            }
                            .buttonStyle(CrispOutlineButtonStyle())
                        }

                        Text("用于在其他软件中选中文字后通过快捷键直接抓取文本并弹窗翻译。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            sectionDivider

            formRow("内存释放") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 16) {
                        HoneyRadioOption(
                            label: "5 分钟",
                            isSelected: settings.idleUnloadMinutes == 5
                        ) { settings.idleUnloadMinutes = 5 }

                        HoneyRadioOption(
                            label: "10 分钟",
                            isSelected: settings.idleUnloadMinutes == 10
                        ) { settings.idleUnloadMinutes = 10 }

                        HoneyRadioOption(
                            label: "30 分钟",
                            isSelected: settings.idleUnloadMinutes == 30
                        ) { settings.idleUnloadMinutes = 30 }

                        HoneyRadioOption(
                            label: "常驻",
                            isSelected: settings.idleUnloadMinutes == 0
                        ) { settings.idleUnloadMinutes = 0 }
                    }

                    Text("本地小模型按需懒加载，连续翻译零等待；空闲达到设定时长后自动释放统一内存。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(SettingsPalette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func enginePreviewCard(
        engine: TranslationEngine,
        subtitle: String,
        icon: String
    ) -> some View {
        let isSelected = settings.defaultEngine == engine
        return Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                settings.defaultEngine = engine
            }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(SettingsPalette.subtleSurface)
                        .frame(height: 68)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    isSelected ? SettingsPalette.honeyGold : SettingsPalette.divider,
                                    lineWidth: isSelected ? 2 : 0.75
                                )
                        )

                    VStack(spacing: 6) {
                        Image(systemName: icon)
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(isSelected ? SettingsPalette.honeyGoldText : SettingsPalette.inkSecondary)
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                    }
                }

                Text(engine.displayName)
                    .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(SettingsPalette.inkPrimary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Local Models Tab

    private var modelsContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Runtime & Mirror settings in clean left-right form rows
            VStack(spacing: 14) {
                formRow("运行状态") {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(runtimeDotColor)
                            .frame(width: 7, height: 7)
                        Text(runtimeStatusLabel)
                            .font(.system(size: 13))
                            .foregroundStyle(SettingsPalette.inkPrimary)
                        Spacer()
                        if modelManager.runtimeState != .idle {
                            Button("释放内存") {
                                modelManager.unloadCurrentModel()
                            }
                            .buttonStyle(CrispOutlineButtonStyle())
                        }
                    }
                }

                formRow("下载源") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 14) {
                            ForEach(HuggingFaceMirror.allCases) { item in
                                HoneyRadioOption(
                                    label: shortMirrorName(item),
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

            // Model Catalog
            VStack(alignment: .leading, spacing: 0) {
                Text("MLX 模型库")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(SettingsPalette.inkPrimary)
                    .padding(.bottom, 10)

                ForEach(settings.allModels) { model in
                    modelRow(model)
                    if model.id != settings.allModels.last?.id {
                        sectionDivider
                    }
                }
            }

            sectionDivider

            // Add Custom Model ID
            formRow("自定义模型") {
                HStack(spacing: 8) {
                    TextField("例如 mlx-community/Qwen3-1.7B-4bit", text: $customModelInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(SettingsPalette.subtleSurface, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(SettingsPalette.divider, lineWidth: 0.75)
                        )

                    Button("添加") {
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

                    Text(model.tierLabel)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(SettingsPalette.honeyGoldText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(SettingsPalette.honeyGold.opacity(0.16), in: Capsule())

                    Text(model.sizeDescription)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettingsPalette.inkSecondary)
                }

                Text(model.summary)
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
                    Text("已就绪 · \(ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file))")
                        .font(.system(size: 11))
                        .foregroundStyle(.green)
                } else if case .failed(let reason) = downloadState {
                    Text("下载失败：\(reason)")
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                switch downloadState {
                case .notDownloaded, .failed:
                    Button("下载") {
                        modelManager.downloadModel(id: model.id)
                    }
                    .buttonStyle(HoneyPrimaryButtonStyle())

                case .downloading:
                    Button("取消") {
                        modelManager.cancelDownload(id: model.id)
                    }
                    .buttonStyle(CrispOutlineButtonStyle())

                case .downloaded:
                    if !isSelected {
                        Button("设为默认") {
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
                    .help("删除本地模型文件")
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
                    .help("从列表移除")
                }
            }
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            if downloadState.isDownloaded {
                settings.selectedModelID = model.id
            }
        }
    }

    // MARK: - Hotkeys Tab

    private var hotkeysContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(spacing: 18) {
                formRow("呼出翻译面板") {
                    VStack(alignment: .leading, spacing: 5) {
                        ShortcutRecorderButton(shortcut: $settings.togglePanelShortcut) {
                            onHotkeysChanged()
                        }
                        Text("随时在任意桌面或全屏应用中快速呼出 / 隐藏 Pancake。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                    }
                }

                sectionDivider

                formRow("全局划词翻译") {
                    VStack(alignment: .leading, spacing: 5) {
                        ShortcutRecorderButton(shortcut: $settings.selectionTranslateShortcut) {
                            onHotkeysChanged()
                        }
                        Text("在浏览器、PDF 或编辑器中选中文字后按下，自动取词并弹出翻译结果。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(SettingsPalette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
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
                .frame(width: 110, alignment: .trailing)
                .padding(.top, 2)

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func shortMirrorName(_ mirror: HuggingFaceMirror) -> String {
        switch mirror {
        case .official: "官方源"
        case .hfMirror: "国内镜像"
        case .custom: "自定义"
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
            "空闲（未占用内存）"
        case .loading(let id):
            "正在加载 \(id.components(separatedBy: "/").last ?? id)…"
        case .ready(let id):
            "已加载 \(id.components(separatedBy: "/").last ?? id)"
        }
    }
}

// MARK: - Shottr-Style Custom Controls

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
    let onChanged: () -> Void

    @State private var isRecording = false
    @State private var eventMonitor: Any?

    var body: some View {
        Button {
            toggleRecording()
        } label: {
            Text(isRecording ? "请按下快捷键…" : shortcut.displayString)
                .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                .foregroundStyle(isRecording ? SettingsPalette.honeyGoldText : SettingsPalette.inkPrimary)
                .frame(minWidth: 120)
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
