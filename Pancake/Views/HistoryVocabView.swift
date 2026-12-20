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

// Negative-space floating card rows for history and vocabulary (zero horizontal table dividers).
struct HistoryVocabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TranslationRecord.createdAt, order: .reverse)
    private var historyRecords: [TranslationRecord]
    @Query(sort: \VocabEntry.createdAt, order: .reverse)
    private var vocabEntries: [VocabEntry]

    let language: AppLanguage
    let onSelectRecord: (TranslationRecord) -> Void
    let onSpeakText: (String) -> Void
    let onDesiredHeightChanged: (CGFloat) -> Void

    @State private var segment: LibrarySegment = .history
    @State private var searchText = ""

    private var desiredHeight: CGFloat {
        let chromeHeight: CGFloat = 88
        let count = segment == .history ? filteredHistory.count : filteredVocab.count
        guard count > 0 else { return chromeHeight + 148 }
        let rowEstimate: CGFloat = segment == .history ? 64 : 84
        let listHeight = min(max(CGFloat(count) * rowEstimate + 16, 136), 310)
        return chromeHeight + listHeight
    }

    var body: some View {
        VStack(spacing: 10) {
            controlStrip
            searchField

            ScrollView {
                LazyVStack(spacing: 4) {
                    if segment == .history {
                        historyList
                    } else {
                        vocabList
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, 4)
        .onAppear {
            onDesiredHeightChanged(desiredHeight)
        }
        .onChange(of: desiredHeight) { _, newHeight in
            onDesiredHeightChanged(newHeight)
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
                            .padding(.horizontal, 11)
                            .frame(height: 23)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? PancakeTheme.activeThumb : .clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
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
        .padding(.horizontal, 16)
    }

    private var searchField: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5))
                .foregroundStyle(PancakeTheme.inkTertiary)
            TextField(
                segment == .history
                    ? L10n.text("搜索历史记录…", en: "Search history…", language: language)
                    : L10n.text("搜索生词本…", en: "Search saved words…", language: language),
                text: $searchText
            )
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(PancakeTheme.inkPrimary)
            if !searchText.isEmpty {
                GhostIconButton(
                    systemName: "xmark",
                    helpText: L10n.text("清除搜索", en: "Clear search", language: language),
                    size: 20,
                    iconSize: 10.5
                ) {
                    searchText = ""
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(PancakeTheme.readingSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .padding(.horizontal, 14)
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
                VocabRow(
                    entry: entry,
                    language: language,
                    onSpeak: { onSpeakText(entry.word) },
                    onDelete: {
                        modelContext.delete(entry)
                        try? modelContext.save()
                    }
                )
            }
        }
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5))
            .foregroundStyle(PancakeTheme.inkTertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, minHeight: 136)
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
            VStack(alignment: .leading, spacing: 4) {
                Text(record.sourceText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(PancakeTheme.inkPrimary)
                    .lineLimit(1)

                Text(record.translatedText)
                    .font(.system(size: 12.5))
                    .foregroundStyle(PancakeTheme.inkSecondary)
                    .lineLimit(2)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isHovering ? PancakeTheme.readingSurface : .clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}

private struct VocabRow: View {
    let entry: VocabEntry
    let language: AppLanguage
    let onSpeak: () -> Void
    let onDelete: () -> Void
    @State private var isHovering = false

    var body: some View {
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
                    size: 22,
                    iconSize: 11.5,
                    action: onSpeak
                )
                GhostIconButton(
                    systemName: "trash",
                    helpText: L10n.text("删除", en: "Remove", language: language),
                    size: 22,
                    iconSize: 11.5,
                    action: onDelete
                )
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
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isHovering ? PancakeTheme.readingSurface : PancakeTheme.subtleFill.opacity(0.45))
        )
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}
