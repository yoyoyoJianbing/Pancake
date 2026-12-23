import SwiftUI

// Airy editorial dictionary card with dual US/UK phonetics, exam tags, word forms, and inline per-item actions.
struct DictionaryCardView: View {
    private static let compactMaxTags = 3
    private static let compactMaxMeanings = 3
    private static let compactMaxDefinitionsPerPOS = 4
    private static let compactMaxEquivalents = 3
    private static let compactMaxExamples = 2

    let entry: DictionaryEntry
    let language: AppLanguage
    let isSavedInVocab: Bool
    let speakPhase: SpeakButtonPhase
    let phaseForAccent: (SpeechAccent) -> SpeakButtonPhase
    let phaseForExample: (String) -> SpeakButtonPhase
    let onSpeakWord: () -> Void
    let onSpeakAccent: (SpeechAccent) -> Void
    let onSpeakExample: (String) -> Void
    let onCopyText: (String) -> Void
    let onToggleVocab: () -> Void

    @State private var isExpanded = false
    @State private var copiedHeader = false

    private var isChineseToEnglishCard: Bool {
        !entry.englishEquivalents.isEmpty
    }

    private var primaryCopyPayload: String {
        isChineseToEnglishCard ? entry.word : entry.summary
    }

    private var primaryCopyHelpText: String {
        if copiedHeader {
            return L10n.text("已复制", en: "Copied", language: language)
        }
        if isChineseToEnglishCard {
            return L10n.text("复制 \"\(entry.word)\"", en: "Copy \"\(entry.word)\"", language: language)
        }
        return L10n.text("复制释义", en: "Copy definitions", language: language)
    }

    private var visibleTags: [String] {
        isExpanded ? entry.examTags : Array(entry.examTags.prefix(Self.compactMaxTags))
    }

    private var visibleMeanings: [DictionaryMeaning] {
        isExpanded ? entry.meanings : Array(entry.meanings.prefix(Self.compactMaxMeanings))
    }

    private var visibleEquivalents: [EnglishEquivalent] {
        isExpanded ? entry.englishEquivalents : Array(entry.englishEquivalents.prefix(Self.compactMaxEquivalents))
    }

    private var visibleExamples: [DictionaryExample] {
        isExpanded ? entry.examples : Array(entry.examples.prefix(Self.compactMaxExamples))
    }

    private var hasHiddenContent: Bool {
        entry.examTags.count > Self.compactMaxTags
            || entry.meanings.count > Self.compactMaxMeanings
            || entry.meanings.contains { $0.definitions.count > Self.compactMaxDefinitionsPerPOS }
            || entry.englishEquivalents.count > Self.compactMaxEquivalents
            || entry.examples.count > Self.compactMaxExamples
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection
            phoneticsSection

            if !visibleEquivalents.isEmpty {
                equivalentsSection
            }

            if !visibleMeanings.isEmpty {
                meaningsSection
            }

            if !entry.wordForms.isEmpty {
                wordFormsSection
            }

            if !visibleExamples.isEmpty {
                examplesSection
            }

            if hasHiddenContent {
                expandToggleRow
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: entry.word) { _, _ in
            isExpanded = false
            copiedHeader = false
        }
    }

    // MARK: - Word, Exam Tags & Inline Header Actions

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(entry.word)
                    .font(.system(size: 20, weight: .semibold))
                    .tracking(-0.35)
                    .foregroundStyle(PancakeTheme.inkPrimary)
                    .textSelection(.enabled)
                    .lineLimit(1)

                if !visibleTags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(visibleTags, id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PancakeTheme.inkTertiary)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 2)
                                .background(PancakeTheme.subtleFill, in: Capsule())
                        }
                    }
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                if !entry.hasDualPhonetics {
                    SpeakIconButton(
                        phase: speakPhase,
                        helpText: L10n.text("朗读发音", en: "Pronounce", language: language),
                        size: 24,
                        iconSize: 12,
                        action: onSpeakWord
                    )
                }

                GhostIconButton(
                    systemName: copiedHeader ? "checkmark" : "doc.on.doc",
                    helpText: primaryCopyHelpText,
                    isActive: copiedHeader,
                    activeColor: .green,
                    size: 24,
                    iconSize: 11.5
                ) {
                    triggerHeaderCopy()
                }

                GhostIconButton(
                    systemName: isSavedInVocab ? "star.fill" : "star",
                    helpText: isSavedInVocab
                        ? L10n.text("移出生词本", en: "Remove from Saved", language: language)
                        : L10n.text("收藏到生词本", en: "Save to Vocabulary", language: language),
                    isActive: isSavedInVocab,
                    activeColor: PancakeTheme.accent,
                    size: 24,
                    iconSize: 11.5,
                    action: onToggleVocab
                )
            }
        }
    }

    // MARK: - Dual US / UK Phonetics

    @ViewBuilder
    private var phoneticsSection: some View {
        if entry.hasDualPhonetics {
            DualPhoneticRow(
                usPhonetic: entry.usPhonetic,
                ukPhonetic: entry.ukPhonetic,
                language: language,
                phaseForAccent: phaseForAccent,
                onSpeakAccent: onSpeakAccent
            )
            .padding(.top, -4)
        } else if let phonetic = entry.phonetic, !phonetic.isEmpty {
            Text(phonetic)
                .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                .foregroundStyle(PancakeTheme.inkTertiary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(PancakeTheme.subtleFill, in: Capsule())
                .textSelection(.enabled)
                .padding(.top, -4)
        }
    }

    // MARK: - Chinese -> English Equivalents

    private var equivalentsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(visibleEquivalents) { item in
                EquivalentRowView(
                    item: item,
                    language: language,
                    speakPhase: phaseForExample(item.text),
                    onSpeak: { onSpeakExample(item.text) },
                    onCopy: { onCopyText(item.text) }
                )
            }
        }
    }

    // MARK: - Structured Meanings

    private var meaningsSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(visibleMeanings) { meaning in
                let defs = isExpanded
                    ? meaning.definitions
                    : Array(meaning.definitions.prefix(Self.compactMaxDefinitionsPerPOS))
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(meaning.partOfSpeech)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PancakeTheme.accent)
                        .frame(minWidth: 32, alignment: .leading)

                    Text(defs.joined(separator: "；"))
                        .font(.system(size: 14, weight: .regular))
                        .lineSpacing(3.5)
                        .foregroundStyle(PancakeTheme.inkPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Compact Inflections Line

    private var wordFormsSection: some View {
        let formatted = entry.wordForms
            .map { "\($0.label) \($0.value)" }
            .joined(separator: "  ·  ")

        return Text(formatted)
            .font(.system(size: 11.5, weight: .regular))
            .lineSpacing(3)
            .foregroundStyle(PancakeTheme.inkTertiary)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 1)
    }

    // MARK: - Bilingual Examples with Per-Sentence Audio

    private var examplesSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(visibleExamples) { example in
                HStack(alignment: .top, spacing: 9) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(PancakeTheme.accent.opacity(0.58))
                        .frame(width: 2)

                    VStack(alignment: .leading, spacing: 2.5) {
                        if !example.english.isEmpty {
                            Text(example.english)
                                .font(.system(size: 12.5, weight: .regular))
                                .lineSpacing(3)
                                .foregroundStyle(PancakeTheme.inkSecondary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !example.chinese.isEmpty {
                            Text(example.chinese)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(PancakeTheme.inkTertiary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Spacer(minLength: 4)

                    if !example.english.isEmpty {
                        SpeakIconButton(
                            phase: phaseForExample(example.english),
                            helpText: L10n.text("朗读例句", en: "Speak example", language: language),
                            size: 22,
                            iconSize: 10.5
                        ) {
                            onSpeakExample(example.english)
                        }
                    }
                }
            }
        }
        .padding(.top, 2)
    }

    // MARK: - Quiet Expand / Collapse Trigger

    private var expandToggleRow: some View {
        Button {
            withAnimation(PancakeTheme.springSnappy) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 4) {
                Text(
                    isExpanded
                        ? L10n.text("收起部分释义", en: "Show less", language: language)
                        : L10n.text("展开全部释义", en: "Show more", language: language)
                )
                .font(.system(size: 11.5, weight: .medium))

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
            .foregroundStyle(PancakeTheme.inkTertiary)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func triggerHeaderCopy() {
        onCopyText(primaryCopyPayload)
        withAnimation(PancakeTheme.springSnappy) {
            copiedHeader = true
        }
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(PancakeTheme.springSnappy) {
                copiedHeader = false
            }
        }
    }
}

// Per-equivalent row with hover-revealed single-term copy button beside its dedicated speaker button.
private struct EquivalentRowView: View {
    let item: EnglishEquivalent
    let language: AppLanguage
    let speakPhase: SpeakButtonPhase
    let onSpeak: () -> Void
    let onCopy: () -> Void

    @State private var isHovering = false
    @State private var copied = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2.5) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    if !item.partOfSpeech.isEmpty {
                        Text(item.partOfSpeech)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(PancakeTheme.accent)
                    }

                    Text(item.text)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(PancakeTheme.inkPrimary)
                        .textSelection(.enabled)
                }

                if !item.explanation.isEmpty {
                    Text(item.explanation)
                        .font(.system(size: 12, weight: .regular))
                        .lineSpacing(3)
                        .foregroundStyle(PancakeTheme.inkTertiary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                if isHovering || copied {
                    GhostIconButton(
                        systemName: copied ? "checkmark" : "doc.on.doc",
                        helpText: copied
                            ? L10n.text("已复制", en: "Copied", language: language)
                            : L10n.text("复制 \"\(item.text)\"", en: "Copy \"\(item.text)\"", language: language),
                        isActive: copied,
                        activeColor: .green,
                        size: 22,
                        iconSize: 10.5
                    ) {
                        onCopy()
                        withAnimation(PancakeTheme.springSnappy) {
                            copied = true
                        }
                        Task {
                            try? await Task.sleep(for: .seconds(1.2))
                            withAnimation(PancakeTheme.springSnappy) {
                                copied = false
                            }
                        }
                    }
                    .transition(.opacity)
                }

                SpeakIconButton(
                    phase: speakPhase,
                    helpText: L10n.text("朗读发音", en: "Pronounce", language: language),
                    size: 22,
                    iconSize: 10.5,
                    action: onSpeak
                )
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}
