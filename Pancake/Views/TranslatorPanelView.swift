import AppKit
import SwiftData
import SwiftUI

private enum PanelTab: String, CaseIterable {
    case translator
    case library
}

// Sculpted negative-space translator panel using tonal surface elevation instead of horizontal rules.
struct TranslatorPanelView: View {
    @Bindable var coordinator: TranslationCoordinator
    let isPinned: Bool
    let onTogglePin: () -> Void
    let onOpenSettings: () -> Void
    let onHeightChange: (CGFloat) -> Void

    private static let headerTotalHeight: CGFloat = 48
    private static let smoothHeightSpring = Animation.spring(response: 0.28, dampingFraction: 0.88)

    @State private var activeTab: PanelTab = .translator
    @State private var copiedFeedback = false
    @State private var inputHeight: CGFloat = 30
    @State private var translatorBodyHeight: CGFloat = 62
    @State private var libraryBodyHeight: CGFloat = 260
    @State private var isDirectionHovering = false

    private var lang: AppLanguage {
        coordinator.settings.appLanguage
    }

    private var targetCardHeight: CGFloat {
        let body = activeTab == .translator ? translatorBodyHeight : libraryBodyHeight
        return min(
            max(Self.headerTotalHeight + body, FloatingPanelController.minCardHeight),
            FloatingPanelController.maxCardHeight
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            // Soft diffused drop shadow synchronized 1:1 with the GPU card spring
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.20))
                .frame(
                    width: FloatingPanelController.cardWidth - 6,
                    height: max(targetCardHeight - 4, 48)
                )
                .blur(radius: 12)
                .offset(y: 6)
                .allowsHitTesting(false)
                .animation(Self.smoothHeightSpring, value: targetCardHeight)

            // Unified native vibrancy shell with subtle top-down specular glass rim
            VStack(spacing: 0) {
                topHeaderBar

                ZStack(alignment: .top) {
                    if activeTab == .translator {
                        translatorCanvas
                            .fixedSize(horizontal: false, vertical: true)
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                proxy.size.height
                            } action: { newBodyHeight in
                                translatorBodyHeight = newBodyHeight
                            }
                            .transition(.opacity)
                    } else {
                        HistoryVocabView(
                            language: lang,
                            onSelectRecord: { record in
                                coordinator.loadRecordIntoPanel(record)
                                withAnimation(Self.smoothHeightSpring) {
                                    activeTab = .translator
                                }
                            },
                            onSpeakText: { text in
                                coordinator.speechService.speak(text, language: .auto)
                            },
                            onDesiredHeightChanged: { newLibraryHeight in
                                libraryBodyHeight = newLibraryHeight
                            }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()
            }
            .frame(width: FloatingPanelController.cardWidth, height: targetCardHeight, alignment: .top)
            .background(VisualEffectBackground(material: .popover, blendingMode: .behindWindow, cornerRadius: 16))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [PancakeTheme.glassRimTop, PancakeTheme.glassRimBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
                    .allowsHitTesting(false)
            )
            .animation(Self.smoothHeightSpring, value: targetCardHeight)
            .animation(.easeOut(duration: 0.16), value: activeTab)
        }
        .frame(
            width: FloatingPanelController.windowWidth,
            height: FloatingPanelController.windowHeight,
            alignment: .top
        )
        .onAppear {
            onHeightChange(targetCardHeight)
        }
        .onChange(of: targetCardHeight) { _, newHeight in
            onHeightChange(newHeight)
        }
    }

    // MARK: - Line-Free Whisper Header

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
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(PancakeTheme.inkPrimary)
                    .padding(.leading, 2)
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
                    withAnimation(Self.smoothHeightSpring) {
                        activeTab = activeTab == .translator ? .library : .translator
                    }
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
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(height: Self.headerTotalHeight)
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
                    .font(.system(size: 9, weight: .semibold))
                Text(dst)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(
                isManual
                    ? PancakeTheme.accent
                    : (isDirectionHovering ? PancakeTheme.inkPrimary : PancakeTheme.inkTertiary)
            )
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        isManual
                            ? PancakeTheme.accent.opacity(0.14)
                            : (isDirectionHovering ? PancakeTheme.subtleFill : .clear)
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(TactileButtonStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isDirectionHovering = hovering
            }
        }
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

    // MARK: - Negative-Space Input + Tonal Reading Surface

    private var translatorCanvas: some View {
        VStack(spacing: 0) {
            inputZone

            if let output = coordinator.output {
                elevatedOutputCard(for: output)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var inputZone: some View {
        HStack(alignment: .top, spacing: 8) {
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
                    SpeakIconButton(
                        phase: coordinator.speakButtonPhase(for: .source),
                        helpText: L10n.text("朗读原文", en: "Speak source", language: lang),
                        size: 24,
                        iconSize: 12,
                        action: coordinator.speakSource
                    )

                    GhostIconButton(
                        systemName: "xmark",
                        helpText: L10n.text("清空", en: "Clear", language: lang),
                        size: 24,
                        iconSize: 11.5,
                        action: coordinator.clearInput
                    )
                }
                .padding(.top, 1)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, coordinator.output == nil ? 18 : 14)
    }

    // MARK: - Luminous Inset Hero Output Card

    private func elevatedOutputCard(for output: TranslationOutput) -> some View {
        let showsBottomActionStrip = hasCopyableOutput(output) && output.dictionary == nil

        return VStack(alignment: .leading, spacing: 0) {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    outputContent(for: output)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, showsBottomActionStrip ? 10 : 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: output.dictionary != nil ? 332 : 245)
            .fixedSize(horizontal: false, vertical: true)

            if showsBottomActionStrip {
                integratedActionStrip(for: output)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(PancakeTheme.readingSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(PancakeTheme.readingSurfaceRim, lineWidth: 0.5)
                .allowsHitTesting(false)
        )
    }

    private func hasCopyableOutput(_ output: TranslationOutput) -> Bool {
        output.errorMessage == nil && !output.copyableText.isEmpty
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
                isSavedInVocab: coordinator.isCurrentEntrySavedInVocab,
                speakPhase: coordinator.speakButtonPhase(for: .dictionaryWord),
                phaseForAccent: { accent in
                    coordinator.speakButtonPhase(for: .wordAccent(accent))
                },
                phaseForExample: { sentence in
                    coordinator.speakButtonPhase(for: .example(sentence))
                },
                onSpeakWord: coordinator.speakDictionaryWord,
                onSpeakAccent: { accent in
                    coordinator.speakWordAccent(dictionary.word, accent: accent)
                },
                onSpeakExample: { sentence in
                    coordinator.speakExample(sentence)
                },
                onCopyText: { text in
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                },
                onToggleVocab: coordinator.toggleVocabBookmark
            )
            .transition(.opacity)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text(output.translatedText)
                    .font(.system(size: 16.5, weight: .regular))
                    .lineSpacing(5.5)
                    .foregroundStyle(PancakeTheme.inkPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                if let phonetics = output.wordPhonetics, phonetics.hasAny {
                    DualPhoneticRow(
                        usPhonetic: phonetics.usPhonetic,
                        ukPhonetic: phonetics.ukPhonetic,
                        language: lang,
                        phaseForAccent: { accent in
                            coordinator.speakButtonPhase(for: .wordAccent(accent))
                        },
                        onSpeakAccent: { accent in
                            coordinator.speakWordAccent(phonetics.word, accent: accent)
                        }
                    )
                    .transition(.opacity)
                }
            }
        }
    }

    private func inlineErrorView(message: String, engine: TranslationEngine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(message)
                .font(.system(size: 13.5, weight: .regular))
                .lineSpacing(3.5)
                .foregroundStyle(PancakeTheme.accent)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                let altName = L10n.engineName(engine.alternate, lang: lang)
                Button(L10n.text("改用\(altName)", en: "Try \(altName)", language: lang)) {
                    coordinator.selectEngine(engine.alternate)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(PancakeTheme.inkPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(PancakeTheme.subtleFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .buttonStyle(TactileButtonStyle())

                if engine == .localMLX {
                    Button(L10n.text("下载本地模型", en: "Download Model", language: lang)) {
                        onOpenSettings()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(PancakeTheme.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .buttonStyle(TactileButtonStyle())
                }
            }
        }
    }

    // Quiet integrated action row resting inside the lower negative space of the reading card
    private func integratedActionStrip(for output: TranslationOutput) -> some View {
        HStack(spacing: 4) {
            GhostIconButton(
                systemName: copiedFeedback ? "checkmark" : "doc.on.doc",
                helpText: copiedFeedback
                    ? L10n.text("已复制", en: "Copied", language: lang)
                    : L10n.text("复制译文", en: "Copy", language: lang),
                isActive: copiedFeedback,
                activeColor: .green,
                size: 26,
                iconSize: 12
            ) {
                copyToPasteboard(output.copyableText)
            }

            SpeakIconButton(
                phase: coordinator.speakButtonPhase(for: .translation),
                helpText: L10n.text("朗读译文", en: "Speak translation", language: lang),
                size: 26,
                iconSize: 12,
                action: coordinator.speakTranslation
            )

            GhostIconButton(
                systemName: coordinator.isCurrentEntrySavedInVocab ? "star.fill" : "star",
                helpText: coordinator.isCurrentEntrySavedInVocab
                    ? L10n.text("移出生词本", en: "Remove from Saved", language: lang)
                    : L10n.text("收藏到生词本", en: "Save to Vocabulary", language: lang),
                isActive: coordinator.isCurrentEntrySavedInVocab,
                activeColor: PancakeTheme.accent,
                size: 26,
                iconSize: 12,
                action: coordinator.toggleVocabBookmark
            )

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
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
