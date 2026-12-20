import SwiftUI

// Airy editorial dictionary layout with generous breathing space and Warm Honey-Gold rail.
struct DictionaryCardView: View {
    let entry: DictionaryEntry
    let language: AppLanguage
    let speakPhase: SpeakButtonPhase
    let onSpeakWord: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerSection
            meaningsSection
            if !entry.examples.isEmpty {
                examplesSection
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headerSection: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(entry.word)
                .font(.system(size: 20, weight: .semibold))
                .tracking(-0.35)
                .foregroundStyle(PancakeTheme.inkPrimary)
                .textSelection(.enabled)

            if let phonetic = entry.phonetic, !phonetic.isEmpty {
                Text(phonetic)
                    .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(PancakeTheme.inkTertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(PancakeTheme.subtleFill, in: Capsule())
                    .textSelection(.enabled)
            }

            Spacer()

            SpeakIconButton(
                phase: speakPhase,
                helpText: L10n.text("朗读发音", en: "Pronounce", language: language),
                size: 24,
                iconSize: 12,
                action: onSpeakWord
            )
        }
    }

    private var meaningsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(entry.meanings) { meaning in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(meaning.partOfSpeech)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PancakeTheme.accent)
                        .frame(minWidth: 32, alignment: .leading)

                    Text(meaning.definitions.joined(separator: "；"))
                        .font(.system(size: 14.5, weight: .regular))
                        .lineSpacing(4)
                        .foregroundStyle(PancakeTheme.inkPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var examplesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(entry.examples) { example in
                HStack(alignment: .top, spacing: 10) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(PancakeTheme.accent.opacity(0.6))
                        .frame(width: 2)

                    VStack(alignment: .leading, spacing: 3) {
                        if !example.english.isEmpty {
                            Text(example.english)
                                .font(.system(size: 13, weight: .regular))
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
                }
            }
        }
        .padding(.top, 2)
    }
}
