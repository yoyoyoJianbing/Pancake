import SwiftData
import SwiftUI

private enum LibrarySegment: String, CaseIterable {
    case history = "历史记录"
    case vocab = "生词本"
}

// Hairline-separated editorial history and vocabulary browser matching the unified panel surface.
struct HistoryVocabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TranslationRecord.createdAt, order: .reverse)
    private var historyRecords: [TranslationRecord]
    @Query(sort: \VocabEntry.createdAt, order: .reverse)
    private var vocabEntries: [VocabEntry]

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
                        Text(tab.rawValue)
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
                Button("清空") {
                    clearHistory()
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(PancakeTheme.inkTertiary)
                .buttonStyle(.plain)
            } else if segment == .vocab && !vocabEntries.isEmpty {
                Menu {
                    Button("导出 Markdown (.md)") {
                        VocabExporter.exportWithPanel(vocabEntries, format: .markdown)
                    }
                    Button("导出 CSV (.csv)") {
                        VocabExporter.exportWithPanel(vocabEntries, format: .csv)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10.5))
                        Text("导出")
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
            TextField(segment == .history ? "筛选历史记录…" : "筛选生词本…", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(PancakeTheme.inkPrimary)
            if !searchText.isEmpty {
                GhostIconButton(systemName: "xmark", helpText: "清除搜索", size: 20) {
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
            emptyState("暂无翻译历史记录")
        } else {
            ForEach(filtered) { record in
                HistoryRow(record: record) {
                    onSelectRecord(record)
                }
                .contextMenu {
                    Button("删除记录", role: .destructive) {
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
            emptyState("暂无收藏生词，翻译后点击星标即可加入")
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
                        GhostIconButton(systemName: "speaker.wave.2", helpText: "朗读", size: 22) {
                            onSpeakText(entry.word)
                        }
                        GhostIconButton(systemName: "trash", helpText: "删除", size: 22) {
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
