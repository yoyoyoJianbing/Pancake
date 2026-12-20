import AppKit
import SwiftUI

// MARK: - Calibrated Zinc + Warm Terracotta Design Tokens

enum PancakeTheme {
    static let springSnappy = Animation.spring(response: 0.28, dampingFraction: 0.82)

    static let inkPrimary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 1.0) // #F4F4F5
            : NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 1.0) // #18181B
    })

    static let inkSecondary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.631, green: 0.631, blue: 0.667, alpha: 1.0) // #A1A1AA
            : NSColor(srgbRed: 0.322, green: 0.322, blue: 0.357, alpha: 1.0) // #52525B
    })

    static let inkTertiary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.443, green: 0.443, blue: 0.478, alpha: 1.0) // #71717A
            : NSColor(srgbRed: 0.443, green: 0.443, blue: 0.478, alpha: 1.0) // #71717A
    })

    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.941, green: 0.761, blue: 0.294, alpha: 1.0) // #F0C24B
            : NSColor(srgbRed: 0.788, green: 0.580, blue: 0.118, alpha: 1.0) // #C9941E
    })

    static let surfaceTint = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 0.72) // #18181B
            : NSColor(srgbRed: 0.980, green: 0.980, blue: 0.984, alpha: 0.76) // #FAFAFB
    })

    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 0.10)
            : NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 0.08)
    })

    static let subtleFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 0.07)
            : NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 0.05)
    })

    static let hoverFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 0.11)
            : NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 0.08)
    })

    static let activeThumb = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.957, green: 0.957, blue: 0.961, alpha: 1.0) // #F4F4F5
            : NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 1.0) // #18181B
    })

    static let activeThumbLabel = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.094, green: 0.094, blue: 0.106, alpha: 1.0)
            : NSColor(srgbRed: 0.980, green: 0.980, blue: 0.984, alpha: 1.0)
    })
}

// MARK: - Native macOS Vibrancy Backing

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Hairline Divider

struct WhisperDivider: View {
    var body: some View {
        Rectangle()
            .fill(PancakeTheme.hairline)
            .frame(height: 0.5)
    }
}

// MARK: - Tactile Ghost Icon Button

struct GhostIconButton: View {
    let systemName: String
    let helpText: String
    var isActive: Bool = false
    var activeColor: Color = PancakeTheme.accent
    var size: CGFloat = 26
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(isActive ? activeColor : (isHovering ? PancakeTheme.inkPrimary : PancakeTheme.inkTertiary))
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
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
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(PancakeTheme.springSnappy, value: configuration.isPressed)
    }
}

// MARK: - Spring Monochrome Engine Switcher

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
        .padding(2)
        .background(PancakeTheme.subtleFill, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(PancakeTheme.hairline, lineWidth: 0.5)
        )
    }
}

// MARK: - Physical Keycap Badge

struct KeycapBadge: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(PancakeTheme.inkSecondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(PancakeTheme.subtleFill, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(PancakeTheme.hairline, lineWidth: 0.75)
            )
    }
}

// MARK: - Skeletal Shimmer Loader

struct ShimmerSkeletonLoader: View {
    let statusLabel: String
    @State private var phase: CGFloat = -0.6

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                shimmerBar(widthFraction: 0.92)
                shimmerBar(widthFraction: 0.74)
                shimmerBar(widthFraction: 0.48)
            }

            Text(statusLabel)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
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
            let barWidth = max(40, geo.size.width * widthFraction)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(PancakeTheme.subtleFill)
                .frame(width: barWidth, height: 11)
                .overlay(alignment: .leading) {
                    LinearGradient(
                        colors: [.clear, PancakeTheme.inkPrimary.opacity(0.08), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: barWidth * 0.45, height: 11)
                    .offset(x: barWidth * phase)
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .frame(height: 11)
    }
}
