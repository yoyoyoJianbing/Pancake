import SwiftData
import SwiftUI

private enum LibrarySegment: CaseIterable {
    case history
    case vocab

    func title(for lang: AppLanguage) -> String {
        switch self {
        case .history: L10n.text("历史记录", en: "History", language: lang)
        case .vocab: L10n.text("生词本", en: "Saved", language: lang)
        }
    }
}

// Hairline-separated editorial history and vocabulary browser matching the unified panel surface.
struct HistoryVocabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TranslationRecord.createdAt, order: .reverse)
    private var historyRecords: [TranslationRecord]
    @Query(sort: \VocabEntry.createdAt, order: .reverse)
    private var vocabEntries: [VocabEntry]

    let language: AppLanguage
    let onSelectRecord: (TranslationRecord) -> Void
    let onSpeakText: (String) -> Void

    @State private var segment: LibrarySegment = .history
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
            controlStrip
            WhisperDivider()
            searchStrip
            WhisperDivider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    if segment == .history {
                        historyList
                    } else {
                        vocabList
                    }
                }
            }
        }
    }

    private var controlStrip: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(LibrarySegment.allCases, id: \.self) { tab in
                    let isSelected = tab == segment
                    Button {
                        segment = tab
                    } label: {
                        Text(tab.title(for: language))
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? PancakeTheme.activeThumbLabel : PancakeTheme.inkSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 22)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? PancakeTheme.activeThumb : .clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(PancakeTheme.subtleFill, in: Capsule(style: .continuous))

            Spacer()

            if segment == .history && !historyRecords.isEmpty {
                Button(L10n.text("清空", en: "Clear", language: language)) {
                    clearHistory()
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(PancakeTheme.inkTertiary)
                .buttonStyle(.plain)
            } else if segment == .vocab && !vocabEntries.isEmpty {
                Menu {
                    Button(L10n.text("导出 Markdown (.md)", en: "Export Markdown (.md)", language: language)) {
                        VocabExporter.exportWithPanel(vocabEntries, format: .markdown)
                    }
                    Button(L10n.text("导出 CSV (.csv)", en: "Export CSV (.csv)", language: language)) {
                        VocabExporter.exportWithPanel(vocabEntries, format: .csv)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10.5))
                        Text(L10n.text("导出", en: "Export", language: language))
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(PancakeTheme.inkSecondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private var searchStrip: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5))
                .foregroundStyle(PancakeTheme.inkTertiary)
            TextField(
                segment == .history
                    ? L10n.text("筛选历史记录…", en: "Filter history…", language: language)
                    : L10n.text("筛选生词本…", en: "Filter saved words…", language: language),
                text: $searchText
            )
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(PancakeTheme.inkPrimary)
            if !searchText.isEmpty {
                GhostIconButton(
                    systemName: "xmark",
                    helpText: L10n.text("清除搜索", en: "Clear search", language: language),
                    size: 20
                ) {
                    searchText = ""
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var historyList: some View {
        let filtered = filteredHistory
        if filtered.isEmpty {
            emptyState(L10n.text("暂无翻译历史记录", en: "No translations yet", language: language))
        } else {
            ForEach(filtered) { record in
                HistoryRow(record: record) {
                    onSelectRecord(record)
                }
                .contextMenu {
                    Button(L10n.text("删除记录", en: "Delete", language: language), role: .destructive) {
                        modelContext.delete(record)
                        try? modelContext.save()
                    }
                }
                WhisperDivider()
                    .padding(.leading, 14)
            }
        }
    }

    @ViewBuilder
    private var vocabList: some View {
        let filtered = filteredVocab
        if filtered.isEmpty {
            emptyState(
                L10n.text(
                    "暂无收藏生词，翻译后点击星标即可加入",
                    en: "No saved words yet. Star any translation to save it here.",
                    language: language
                )
            )
        } else {
            ForEach(filtered) { entry in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(entry.word)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(PancakeTheme.inkPrimary)
                            .textSelection(.enabled)
                        if !entry.phonetic.isEmpty {
                            Text(entry.phonetic)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(PancakeTheme.inkTertiary)
                        }
                        Spacer()
                        GhostIconButton(
                            systemName: "speaker.wave.2",
                            helpText: L10n.text("朗读", en: "Speak", language: language),
                            size: 22
                        ) {
                            onSpeakText(entry.word)
                        }
                        GhostIconButton(
                            systemName: "trash",
                            helpText: L10n.text("删除", en: "Remove", language: language),
                            size: 22
                        ) {
                            modelContext.delete(entry)
                            try? modelContext.save()
                        }
                    }

                    Text(entry.meaningSummary)
                        .font(.system(size: 12.5))
                        .foregroundStyle(PancakeTheme.inkSecondary)
                        .lineLimit(2)
                        .textSelection(.enabled)

                    if !entry.exampleSentence.isEmpty {
                        Text(entry.exampleSentence)
                            .font(.system(size: 11.5))
                            .foregroundStyle(PancakeTheme.inkTertiary)
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                WhisperDivider()
                    .padding(.leading, 14)
            }
        }
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5))
            .foregroundStyle(PancakeTheme.inkTertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: 220)
    }

    private var filteredHistory: [TranslationRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return historyRecords }
        return historyRecords.filter {
            $0.sourceText.lowercased().contains(query)
                || $0.translatedText.lowercased().contains(query)
        }
    }

    private var filteredVocab: [VocabEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return vocabEntries }
        return vocabEntries.filter {
            $0.word.lowercased().contains(query)
                || $0.meaningSummary.lowercased().contains(query)
        }
    }

    private func clearHistory() {
        for record in historyRecords {
            modelContext.delete(record)
        }
        try? modelContext.save()
    }
}

private struct HistoryRow: View {
    let record: TranslationRecord
    let onTap: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 3) {
                Text(record.sourceText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(PancakeTheme.inkPrimary)
                    .lineLimit(1)

                Text(record.translatedText)
                    .font(.system(size: 12.5))
                    .foregroundStyle(PancakeTheme.inkSecondary)
                    .lineLimit(2)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isHovering ? PancakeTheme.subtleFill : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}
