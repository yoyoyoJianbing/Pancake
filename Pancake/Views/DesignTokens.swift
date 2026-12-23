import AppKit
import SwiftUI

// MARK: - Calibrated Zinc + Warm Honey-Gold Design Tokens

enum PancakeTheme {
    static let springSnappy = Animation.spring(response: 0.28, dampingFraction: 0.84)

    static let inkPrimary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.960, green: 0.960, blue: 0.968, alpha: 1.0) // #F5F5F7
            : NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 1.0) // #18181B
    })

    static let inkSecondary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.655, green: 0.655, blue: 0.690, alpha: 1.0) // #A7A7B0
            : NSColor(srgbRed: 0.322, green: 0.322, blue: 0.357, alpha: 1.0) // #52525B
    })

    static let inkTertiary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.480, green: 0.480, blue: 0.515, alpha: 1.0) // #7A7A83
            : NSColor(srgbRed: 0.455, green: 0.455, blue: 0.490, alpha: 1.0) // #74747D
    })

    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.941, green: 0.761, blue: 0.294, alpha: 1.0) // #F0C24B
            : NSColor(srgbRed: 0.788, green: 0.580, blue: 0.118, alpha: 1.0) // #C9941E
    })

    // Inset luminous tonal surface separating hero output from translucent input without harsh lines
    static let readingSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.065)
            : NSColor(white: 1.0, alpha: 0.68)
    })

    static let readingSurfaceRim = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.09)
            : NSColor(white: 0.0, alpha: 0.05)
    })

    static let glassRimTop = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.17)
            : NSColor(white: 1.0, alpha: 0.72)
    })

    static let glassRimBottom = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.04)
            : NSColor(white: 0.0, alpha: 0.06)
    })

    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.08)
            : NSColor(white: 0.0, alpha: 0.06)
    })

    static let subtleFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.07)
            : NSColor(white: 0.0, alpha: 0.045)
    })

    static let hoverFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.11)
            : NSColor(white: 0.0, alpha: 0.075)
    })

    static let activeThumb = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 1.0) // #F4F4F5
            : NSColor(srgbRed: 0.110, green: 0.110, blue: 0.122, alpha: 1.0) // #1C1C1F
    })

    static let activeThumbLabel = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 1.0)
            : NSColor(srgbRed: 0.985, green: 0.985, blue: 0.990, alpha: 1.0)
    })
}

// MARK: - Native macOS Vibrancy Backing

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var cornerRadius: CGFloat = 16

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.layer?.cornerRadius = cornerRadius
    }
}

// MARK: - Tactile Ghost Icon Button

struct GhostIconButton: View {
    let systemName: String
    let helpText: String
    var isActive: Bool = false
    var activeColor: Color = PancakeTheme.accent
    var size: CGFloat = 28
    var iconSize: CGFloat = 12.5
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(isActive ? activeColor : (isHovering ? PancakeTheme.inkPrimary : PancakeTheme.inkTertiary))
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isHovering ? PancakeTheme.hoverFill : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(TactileButtonStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .help(helpText)
    }
}

struct TactileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(PancakeTheme.springSnappy, value: configuration.isPressed)
    }
}

// MARK: - Speaker Button with Loading Spinner & Animated Wave State

enum SpeakButtonPhase: Equatable {
    case idle
    case loading
    case playing
}

struct SpeakIconButton: View {
    let phase: SpeakButtonPhase
    let helpText: String
    var size: CGFloat = 26
    var iconSize: CGFloat = 12
    let action: () -> Void

    @State private var isHovering = false
    @State private var spinAngle: Double = 0

    var body: some View {
        Button(action: action) {
            ZStack {
                switch phase {
                case .idle:
                    Image(systemName: "speaker.wave.2")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(isHovering ? PancakeTheme.inkPrimary : PancakeTheme.inkTertiary)

                case .loading:
                    ZStack {
                        Circle()
                            .stroke(PancakeTheme.accent.opacity(0.22), lineWidth: 1.5)
                        Circle()
                            .trim(from: 0, to: 0.72)
                            .stroke(
                                PancakeTheme.accent,
                                style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(spinAngle))
                    }
                    .frame(width: iconSize, height: iconSize)
                    .onAppear {
                        spinAngle = 0
                        withAnimation(.linear(duration: 0.75).repeatForever(autoreverses: false)) {
                            spinAngle = 360
                        }
                    }
                    .onDisappear {
                        spinAngle = 0
                    }

                case .playing:
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(PancakeTheme.accent)
                        .symbolEffect(.variableColor.iterative.dimInactiveLayers)
                }
            }
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(backgroundColor)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileButtonStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .help(helpText)
    }

    private var backgroundColor: Color {
        if phase != .idle {
            return PancakeTheme.accent.opacity(isHovering ? 0.18 : 0.12)
        }
        return isHovering ? PancakeTheme.hoverFill : .clear
    }
}

// MARK: - Interactive US / UK Phonetic Pill

struct PhoneticPillButton: View {
    let accentLabel: String
    let phonetic: String
    let phase: SpeakButtonPhase
    let helpText: String
    let action: () -> Void

    @State private var isHovering = false
    @State private var spinAngle: Double = 0

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(accentLabel)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(phase != .idle ? PancakeTheme.accent : PancakeTheme.inkTertiary)

                Text(phonetic)
                    .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(
                        phase != .idle
                            ? PancakeTheme.inkPrimary
                            : (isHovering ? PancakeTheme.inkPrimary : PancakeTheme.inkSecondary)
                    )
                    .lineLimit(1)

                speakerGlyph
                    .frame(width: 11, height: 11)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(pillFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        phase != .idle ? PancakeTheme.accent.opacity(0.32) : .clear,
                        lineWidth: 0.75
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(TactileButtonStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .help(helpText)
    }

    @ViewBuilder
    private var speakerGlyph: some View {
        switch phase {
        case .idle:
            Image(systemName: "speaker.wave.2")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(isHovering ? PancakeTheme.inkPrimary : PancakeTheme.inkTertiary)

        case .loading:
            ZStack {
                Circle()
                    .stroke(PancakeTheme.accent.opacity(0.24), lineWidth: 1.4)
                Circle()
                    .trim(from: 0, to: 0.72)
                    .stroke(
                        PancakeTheme.accent,
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                    )
                    .rotationEffect(.degrees(spinAngle))
            }
            .frame(width: 10, height: 10)
            .onAppear {
                spinAngle = 0
                withAnimation(.linear(duration: 0.75).repeatForever(autoreverses: false)) {
                    spinAngle = 360
                }
            }
            .onDisappear {
                spinAngle = 0
            }

        case .playing:
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(PancakeTheme.accent)
                .symbolEffect(.variableColor.iterative.dimInactiveLayers)
        }
    }

    private var pillFill: Color {
        if phase != .idle {
            return PancakeTheme.accent.opacity(isHovering ? 0.16 : 0.11)
        }
        return isHovering ? PancakeTheme.hoverFill : PancakeTheme.subtleFill
    }
}

struct DualPhoneticRow: View {
    let usPhonetic: String?
    let ukPhonetic: String?
    let language: AppLanguage
    let phaseForAccent: (SpeechAccent) -> SpeakButtonPhase
    let onSpeakAccent: (SpeechAccent) -> Void

    var body: some View {
        HStack(spacing: 7) {
            if let us = usPhonetic, !us.isEmpty {
                PhoneticPillButton(
                    accentLabel: L10n.text("美", en: "US", language: language),
                    phonetic: us,
                    phase: phaseForAccent(.us),
                    helpText: L10n.text("美音朗读", en: "American pronunciation", language: language)
                ) {
                    onSpeakAccent(.us)
                }
            }

            if let uk = ukPhonetic, !uk.isEmpty {
                PhoneticPillButton(
                    accentLabel: L10n.text("英", en: "UK", language: language),
                    phonetic: uk,
                    phase: phaseForAccent(.uk),
                    helpText: L10n.text("英音朗读", en: "British pronunciation", language: language)
                ) {
                    onSpeakAccent(.uk)
                }
            }
        }
    }
}

// MARK: - Monochrome Icon Engine Switcher

struct EngineSegmentedSwitch: View {
    let selection: TranslationEngine
    let language: AppLanguage
    let onSelect: (TranslationEngine) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(TranslationEngine.allCases) { engine in
                let isSelected = engine == selection
                Button {
                    onSelect(engine)
                } label: {
                    Image(systemName: engine.systemImage)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? PancakeTheme.activeThumbLabel : PancakeTheme.inkSecondary)
                        .frame(width: 28, height: 22)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? PancakeTheme.activeThumb : .clear)
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(L10n.engineName(engine, lang: language))
            }
        }
        .padding(2.5)
        .background(PancakeTheme.subtleFill, in: Capsule(style: .continuous))
    }
}

// MARK: - Skeletal Shimmer Loader

struct ShimmerSkeletonLoader: View {
    let statusLabel: String
    @State private var phase: CGFloat = -0.6

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            VStack(alignment: .leading, spacing: 9) {
                shimmerBar(widthFraction: 0.88)
                shimmerBar(widthFraction: 0.64)
            }

            Text(statusLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(PancakeTheme.inkTertiary)
                .padding(.top, 2)
        }
        .onAppear {
            withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                phase = 1.6
            }
        }
    }

    private func shimmerBar(widthFraction: CGFloat) -> some View {
        GeometryReader { geo in
            let barWidth = max(44, geo.size.width * widthFraction)
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(PancakeTheme.subtleFill)
                .frame(width: barWidth, height: 11)
                .overlay(alignment: .leading) {
                    LinearGradient(
                        colors: [.clear, PancakeTheme.inkPrimary.opacity(0.09), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: barWidth * 0.45, height: 11)
                    .offset(x: barWidth * phase)
                }
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .frame(height: 11)
    }
}
