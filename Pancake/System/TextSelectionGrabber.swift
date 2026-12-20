import AppKit
@preconcurrency import ApplicationServices
import Carbon.HIToolbox
import Foundation

// Grabs currently selected text from the frontmost application.
// Uses Accessibility API first, then falls back to simulated Cmd+C while preserving clipboard contents.
@MainActor
enum TextSelectionGrabber {
    static var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    static func requestAccessibilityPermission() {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true]
        AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    static func grabSelectedText() async -> String? {
        guard hasAccessibilityPermission else {
            requestAccessibilityPermission()
            return nil
        }

        if let direct = readViaAccessibility(), !direct.isEmpty {
            return direct
        }

        return await readViaSimulatedCopy()
    }

    private static func readViaAccessibility() -> String? {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedObject: CFTypeRef?
        let focusStatus = AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedObject
        )
        guard focusStatus == .success, let focusedObject else { return nil }
        guard CFGetTypeID(focusedObject) == AXUIElementGetTypeID() else { return nil }

        let focusedElement = focusedObject as! AXUIElement
        var selectedTextValue: CFTypeRef?
        let textStatus = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXSelectedTextAttribute as CFString,
            &selectedTextValue
        )
        guard textStatus == .success, let text = selectedTextValue as? String else {
            return nil
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func readViaSimulatedCopy() async -> String? {
        let pasteboard = NSPasteboard.general
        let savedSnapshot = snapshotPasteboard(pasteboard)
        let originalChangeCount = pasteboard.changeCount

        postCopyShortcut()

        // Wait briefly for the frontmost app to write the selection into the pasteboard
        var copiedText: String?
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(35))
            if pasteboard.changeCount != originalChangeCount {
                copiedText = pasteboard.string(forType: .string)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }

        restorePasteboard(pasteboard, from: savedSnapshot)
        if let copiedText, !copiedText.isEmpty {
            return copiedText
        }
        return nil
    }

    private static func postCopyShortcut() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private static func snapshotPasteboard(_ pasteboard: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        guard let items = pasteboard.pasteboardItems else { return [] }
        return items.map { item in
            var dict: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    dict[type] = data
                }
            }
            return dict
        }
    }

    private static func restorePasteboard(
        _ pasteboard: NSPasteboard,
        from snapshot: [[NSPasteboard.PasteboardType: Data]]
    ) {
        pasteboard.clearContents()
        guard !snapshot.isEmpty else { return }
        let items: [NSPasteboardItem] = snapshot.map { entry in
            let item = NSPasteboardItem()
            for (type, data) in entry {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(items)
    }
}
