import AppKit
import SwiftData
import SwiftUI

private enum PanelTab: String, CaseIterable {
    case translator
    case library
}

// Unified borderless architectural translator panel with adaptive downward height.
struct TranslatorPanelView: View {
    @Bindable var coordinator: TranslationCoordinator
    let isPinned: Bool
    let onTogglePin: () -> Void
    let onOpenSettings: () -> Void
    let onHeightChange: (CGFloat) -> Void

    @State private var activeTab: PanelTab = .translator
    @State private var copiedFeedback = false
    @State private var inputHeight: CGFloat = 28

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            WhisperDivider()

            if activeTab == .translator {
                translatorCanvas
            } else {
                HistoryVocabView(
                    onSelectRecord: { record in
                        coordinator.loadRecordIntoPanel(record)
                        activeTab = .translator
                    },
                    onSpeakText: { text in
                        coordinator.speechService.speak(text, language: .auto)
                    }
                )
                .frame(height: 416)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            onHeightChange(newHeight)
        }
        .frame(width: FloatingPanelController.panelWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(VisualEffectBackground(material: .popover, blendingMode: .behindWindow))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Whisper Header

    private var topHeaderBar: some View {
        HStack(spacing: 8) {
            if activeTab == .translator {
                EngineSegmentedSwitch(selection: coordinator.activeEngine) { engine in
                    coordinator.selectEngine(engine)
                }

                directionSwitchButton
            } else {
                Text("历史与生词本")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PancakeTheme.inkPrimary)
            }

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                GhostIconButton(
                    systemName: activeTab == .translator ? "clock.arrow.circlepath" : "arrow.uturn.backward",
                    helpText: activeTab == .translator ? "历史记录与生词本" : "返回翻译",
                    isActive: activeTab == .library
                ) {
                    activeTab = activeTab == .translator ? .library : .translator
                }

                GhostIconButton(
                    systemName: isPinned ? "pin.fill" : "pin",
                    helpText: isPinned ? "取消置顶" : "置顶面板",
                    isActive: isPinned,
                    action: onTogglePin
                )

                GhostIconButton(
                    systemName: "gearshape",
                    helpText: "设置与本地模型",
                    action: onOpenSettings
                )
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
    }

    private var directionSwitchButton: some View {
        let isManual = coordinator.manualDirection != nil
        let dir = coordinator.resolvedDirection
        let src = dir.source == .chinese ? "中" : "英"
        let dst = dir.target == .chinese ? "中" : "英"

        return Button {
            withAnimation(PancakeTheme.springSnappy) {
                coordinator.swapDirection()
            }
        } label: {
            HStack(spacing: 4) {
                Text(src)
                    .font(.system(size: 11.5, weight: .medium))
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(dst)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(isManual ? PancakeTheme.accent : PancakeTheme.inkSecondary)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(
                isManual ? PancakeTheme.accent.opacity(0.12) : PancakeTheme.subtleFill,
                in: Capsule(style: .continuous)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(TactileButtonStyle())
        .help(isManual ? "已手动指定方向，点击切换（清空输入后恢复自动检测）" : "自动检测中，点击可手动切换英汉方向")
    }

    // MARK: - Unified Translator Canvas

    private var translatorCanvas: some View {
        VStack(spacing: 0) {
            inputZone
            if let output = coordinator.output {
                WhisperDivider()
                outputZone(for: output)
                if output.errorMessage == nil, !output.copyableText.isEmpty {
                    WhisperDivider()
                    footerBar(for: output)
                }
            }
        }
    }

    private var inputZone: some View {
        HStack(alignment: .top, spacing: 6) {
            TranslatorTextView(
                text: $coordinator.inputText,
                placeholder: "输入或粘贴中英文，自动检测并翻译",
                onEditingChanged: { text, isComposing, isPaste in
                    coordinator.handleInputEdited(
                        text,
                        isComposingIME: isComposing,
                        isPaste: isPaste
                    )
                },
                onImmediateSubmit: {
                    coordinator.translateCurrentInput()
                },
                onContentHeightChanged: { measured in
                    inputHeight = measured
                }
            )
            .frame(height: inputHeight)

            if !coordinator.inputText.isEmpty {
                HStack(spacing: 2) {
                    GhostIconButton(
                        systemName: "speaker.wave.2",
                        helpText: "朗读原文",
                        size: 22,
                        action: coordinator.speakSource
                    )

                    GhostIconButton(
                        systemName: "xmark",
                        helpText: "清空输入",
                        size: 22,
                        action: coordinator.clearInput
                    )
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Hero Output Zone

    private func outputZone(for output: TranslationOutput) -> some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 10) {
                outputContent(for: output)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 270)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func outputContent(for output: TranslationOutput) -> some View {
        if let errorMessage = output.errorMessage {
            inlineErrorView(message: errorMessage, engine: output.engine)
        } else if case .loading = coordinator.modelManager.runtimeState,
                  output.engine == .localMLX,
                  output.translatedText.isEmpty {
            ShimmerSkeletonLoader(statusLabel: "加载模型中…")
        } else if output.isStreaming && output.translatedText.isEmpty && output.dictionary == nil {
            ShimmerSkeletonLoader(statusLabel: "翻译中…")
        } else if let dictionary = output.dictionary {
            DictionaryCardView(
                entry: dictionary,
                onSpeakWord: coordinator.speakSource
            )
            .transition(.opacity)
        } else {
            Text(output.translatedText)
                .font(.system(size: 15.5, weight: .regular))
                .lineSpacing(5)
                .foregroundStyle(PancakeTheme.inkPrimary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func inlineErrorView(message: String, engine: TranslationEngine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
                .font(.system(size: 13, weight: .regular))
                .lineSpacing(3)
                .foregroundStyle(PancakeTheme.accent)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button("改用\(engine.alternate.displayName)") {
                    coordinator.selectEngine(engine.alternate)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(PancakeTheme.inkPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PancakeTheme.subtleFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .buttonStyle(TactileButtonStyle())

                if engine == .localMLX {
                    Button("下载本地模型") {
                        onOpenSettings()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(PancakeTheme.accent, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .buttonStyle(TactileButtonStyle())
                }
            }
        }
    }

    // MARK: - Quiet Action Footer

    private func footerBar(for output: TranslationOutput) -> some View {
        HStack(spacing: 6) {
            GhostIconButton(
                systemName: copiedFeedback ? "checkmark" : "doc.on.doc",
                helpText: copiedFeedback ? "已复制" : "复制译文",
                isActive: copiedFeedback,
                activeColor: .green,
                size: 24
            ) {
                copyToPasteboard(output.copyableText)
            }

            GhostIconButton(
                systemName: "speaker.wave.2",
                helpText: "朗读译文",
                size: 24,
                action: coordinator.speakTranslation
            )

            GhostIconButton(
                systemName: coordinator.isCurrentEntrySavedInVocab ? "star.fill" : "star",
                helpText: coordinator.isCurrentEntrySavedInVocab ? "移出生词本" : "收藏到生词本",
                isActive: coordinator.isCurrentEntrySavedInVocab,
                activeColor: PancakeTheme.accent,
                size: 24,
                action: coordinator.toggleVocabBookmark
            )

            Spacer()
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        withAnimation(PancakeTheme.springSnappy) {
            copiedFeedback = true
        }
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(PancakeTheme.springSnappy) {
                copiedFeedback = false
            }
        }
    }
}
