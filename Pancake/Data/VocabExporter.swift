import AppKit
import Foundation
import UniformTypeIdentifiers

enum VocabExportFormat: String, CaseIterable, Identifiable {
    case markdown
    case csv

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .markdown: "md"
        case .csv: "csv"
        }
    }

    var contentType: UTType {
        switch self {
        case .markdown: UTType(filenameExtension: "md") ?? .plainText
        case .csv: .commaSeparatedText
        }
    }
}

enum VocabExporter {
    static func render(_ entries: [VocabEntry], format: VocabExportFormat) -> String {
        switch format {
        case .markdown: renderMarkdown(entries)
        case .csv: renderCSV(entries)
        }
    }

    @MainActor
    static func exportWithPanel(_ entries: [VocabEntry], format: VocabExportFormat) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        panel.nameFieldStringValue = "Pancake-Vocab.\(format.fileExtension)"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        let content = render(entries, format: format)
        try? content.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func renderMarkdown(_ entries: [VocabEntry]) -> String {
        var lines: [String] = [
            "# Pancake 生词本",
            "",
            "| 词汇 | 音标 | 释义 | 例句 |",
            "| --- | --- | --- | --- |"
        ]
        for entry in entries {
            let word = escapeMarkdown(entry.word)
            let phonetic = escapeMarkdown(entry.phonetic)
            let meaning = escapeMarkdown(entry.meaningSummary)
            let example = escapeMarkdown(entry.exampleSentence)
            lines.append("| \(word) | \(phonetic) | \(meaning) | \(example) |")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func renderCSV(_ entries: [VocabEntry]) -> String {
        var lines: [String] = ["Word,Phonetic,Meaning,Example,CreatedAt"]
        let formatter = ISO8601DateFormatter()
        for entry in entries {
            let fields = [
                entry.word,
                entry.phonetic,
                entry.meaningSummary,
                entry.exampleSentence,
                formatter.string(from: entry.createdAt)
            ].map(escapeCSV)
            lines.append(fields.joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func escapeMarkdown(_ text: String) -> String {
        text
            .replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: "<br>")
    }

    private static func escapeCSV(_ field: String) -> String {
        let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
        if escaped.contains(",") || escaped.contains("\"") || escaped.contains("\n") {
            return "\"\(escaped)\""
        }
        return escaped
    }
}
