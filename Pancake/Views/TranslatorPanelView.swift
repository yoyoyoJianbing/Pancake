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

    private var lang: AppLanguage {
        coordinator.settings.appLanguage
    }

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            WhisperDivider()

            if activeTab == .translator {
                translatorCanvas
            } else {
                HistoryVocabView(
                    language: lang,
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
                EngineSegmentedSwitch(
                    selection: coordinator.activeEngine,
                    language: lang
                ) { engine in
                    coordinator.selectEngine(engine)
                }

                directionSwitchButton
            } else {
                Text(L10n.text("历史与生词本", en: "History & Saved", language: lang))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PancakeTheme.inkPrimary)
            }

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                GhostIconButton(
                    systemName: activeTab == .translator ? "clock.arrow.circlepath" : "arrow.uturn.backward",
                    helpText: activeTab == .translator
                        ? L10n.text("历史记录与生词本", en: "History & Saved", language: lang)
                        : L10n.text("返回翻译", en: "Back to Translator", language: lang),
                    isActive: activeTab == .library
                ) {
                    activeTab = activeTab == .translator ? .library : .translator
                }

                GhostIconButton(
                    systemName: isPinned ? "pin.fill" : "pin",
                    helpText: isPinned
                        ? L10n.text("取消置顶", en: "Unpin window", language: lang)
                        : L10n.text("置顶面板", en: "Keep on top", language: lang),
                    isActive: isPinned,
                    action: onTogglePin
                )

                GhostIconButton(
                    systemName: "gearshape",
                    helpText: L10n.text("设置", en: "Settings", language: lang),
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
        let src = L10n.directionShort(dir.source, lang: lang)
        let dst = L10n.directionShort(dir.target, lang: lang)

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
        .help(
            isManual
                ? L10n.text(
                    "已手动指定方向，点击切换（清空后恢复自动检测）",
                    en: "Manual direction active. Click to swap, or clear input for auto-detect.",
                    language: lang
                )
                : L10n.text(
                    "自动检测中，点击可手动切换方向",
                    en: "Auto-detecting language. Click to swap manually.",
                    language: lang
                )
        )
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
                placeholder: L10n.text(
                    "输入或粘贴中英文，自动检测并翻译",
                    en: "Type or paste to translate…",
                    language: lang
                ),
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
                        helpText: L10n.text("朗读原文", en: "Speak source", language: lang),
                        size: 22,
                        action: coordinator.speakSource
                    )

                    GhostIconButton(
                        systemName: "xmark",
                        helpText: L10n.text("清空", en: "Clear", language: lang),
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
            ShimmerSkeletonLoader(
                statusLabel: L10n.text("加载模型中…", en: "Loading model…", language: lang)
            )
        } else if output.isStreaming && output.translatedText.isEmpty && output.dictionary == nil {
            ShimmerSkeletonLoader(
                statusLabel: L10n.text("翻译中…", en: "Translating…", language: lang)
            )
        } else if let dictionary = output.dictionary {
            DictionaryCardView(
                entry: dictionary,
                language: lang,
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
                let altName = L10n.engineName(engine.alternate, lang: lang)
                Button(L10n.text("改用\(altName)", en: "Try \(altName)", language: lang)) {
                    coordinator.selectEngine(engine.alternate)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(PancakeTheme.inkPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PancakeTheme.subtleFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .buttonStyle(TactileButtonStyle())

                if engine == .localMLX {
                    Button(L10n.text("下载本地模型", en: "Download Model", language: lang)) {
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
                helpText: copiedFeedback
                    ? L10n.text("已复制", en: "Copied", language: lang)
                    : L10n.text("复制译文", en: "Copy", language: lang),
                isActive: copiedFeedback,
                activeColor: .green,
                size: 24
            ) {
                copyToPasteboard(output.copyableText)
            }

            GhostIconButton(
                systemName: "speaker.wave.2",
                helpText: L10n.text("朗读译文", en: "Speak translation", language: lang),
                size: 24,
                action: coordinator.speakTranslation
            )

            GhostIconButton(
                systemName: coordinator.isCurrentEntrySavedInVocab ? "star.fill" : "star",
                helpText: coordinator.isCurrentEntrySavedInVocab
                    ? L10n.text("移出生词本", en: "Remove from Saved", language: lang)
                    : L10n.text("收藏到生词本", en: "Save to Vocabulary", language: lang),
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
