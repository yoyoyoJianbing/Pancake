import AppKit
import SwiftUI

// Native NSTextView wrapper with proper macOS IME (markedText) handling and exact intrinsic height.
struct TranslatorTextView: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onEditingChanged: (_ text: String, _ isComposing: Bool, _ isPaste: Bool) -> Void
    let onImmediateSubmit: () -> Void
    let onContentHeightChanged: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true

        let textView = IMEAwareTextView()
        textView.delegate = context.coordinator
        textView.drawsBackground = false
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.font = NSFont.systemFont(ofSize: 14.5, weight: .regular)
        textView.textColor = NSColor(PancakeTheme.inkSecondary)
        textView.insertionPointColor = NSColor(PancakeTheme.accent)
        textView.textContainerInset = NSSize(width: 0, height: 3)
        textView.textContainer?.lineFragmentPadding = 2
        textView.textContainer?.widthTracksTextView = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.placeholderString = placeholder

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        textView.defaultParagraphStyle = paragraph
        textView.typingAttributes = [
            .font: NSFont.systemFont(ofSize: 14.5, weight: .regular),
            .foregroundColor: NSColor(PancakeTheme.inkSecondary),
            .paragraphStyle: paragraph
        ]

        textView.onMarkedTextStateChanged = { [weak coordinator = context.coordinator, weak textView] in
            guard let textView, let coordinator else { return }
            textView.needsDisplay = true
            coordinator.reportHeight(for: textView)
            if textView.hasMarkedText() {
                coordinator.parent.onEditingChanged(textView.string, true, false)
            }
        }

        textView.onPasteTriggered = { [weak coordinator = context.coordinator] in
            coordinator?.markNextChangeAsPaste()
        }

        scrollView.documentView = textView
        context.coordinator.textView = textView
        textView.string = text

        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
            context.coordinator.reportHeight(for: textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView else { return }
        textView.placeholderString = placeholder

        // Never overwrite textView while IME composition is active
        if !textView.hasMarkedText(), textView.string != text {
            context.coordinator.isProgrammaticUpdate = true
            textView.string = text
            textView.needsDisplay = true
            context.coordinator.isProgrammaticUpdate = false
            context.coordinator.reportHeight(for: textView)
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TranslatorTextView
        weak var textView: IMEAwareTextView?
        var isProgrammaticUpdate = false
        private var nextChangeIsPaste = false
        private var lastReportedHeight: CGFloat = 0

        init(parent: TranslatorTextView) {
            self.parent = parent
        }

        func markNextChangeAsPaste() {
            nextChangeIsPaste = true
        }

        func textDidChange(_ notification: Notification) {
            guard !isProgrammaticUpdate, let textView else { return }
            let isComposing = textView.hasMarkedText()
            let wasPaste = nextChangeIsPaste
            nextChangeIsPaste = false

            textView.needsDisplay = true
            reportHeight(for: textView)

            if !isComposing {
                let latest = textView.string
                if parent.text != latest {
                    parent.text = latest
                }
                parent.onEditingChanged(latest, false, wasPaste)
            } else {
                parent.onEditingChanged(textView.string, true, false)
            }
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                let flags = NSApp.currentEvent?.modifierFlags ?? []
                if flags.contains(.shift) {
                    textView.insertNewlineIgnoringFieldEditor(nil)
                    return true
                }
                // Only submit when IME is not actively composing a candidate
                if !textView.hasMarkedText() {
                    parent.onImmediateSubmit()
                    return true
                }
            }
            return false
        }

        func reportHeight(for textView: NSTextView) {
            guard let layoutManager = textView.layoutManager,
                  let textContainer = textView.textContainer else {
                return
            }
            layoutManager.ensureLayout(for: textContainer)
            let usedRect = layoutManager.usedRect(for: textContainer)
            let insetHeight = textView.textContainerInset.height * 2
            let measured = min(max(ceil(usedRect.height + insetHeight + 2), 28), 104)
            if abs(measured - lastReportedHeight) > 0.5 {
                lastReportedHeight = measured
                parent.onContentHeightChanged(measured)
            }
        }
    }
}

// Subclass drawing placeholder only when both string is empty AND no IME marked text exists.
final class IMEAwareTextView: NSTextView {
    var placeholderString: String = ""
    var onMarkedTextStateChanged: (() -> Void)?
    var onPasteTriggered: (() -> Void)?

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        onMarkedTextStateChanged?()
    }

    override func unmarkText() {
        super.unmarkText()
        onMarkedTextStateChanged?()
    }

    override func paste(_ sender: Any?) {
        onPasteTriggered?()
        super.paste(sender)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText(), !placeholderString.isEmpty else { return }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? NSFont.systemFont(ofSize: 14, weight: .regular),
            .foregroundColor: NSColor(PancakeTheme.inkTertiary).withAlphaComponent(0.75)
        ]
        let origin = NSPoint(
            x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 2),
            y: textContainerInset.height
        )
        NSAttributedString(string: placeholderString, attributes: attributes).draw(at: origin)
    }
}
