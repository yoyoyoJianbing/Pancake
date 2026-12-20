import AppKit
import SwiftUI

enum PanelPlacement {
    case belowStatusItem
    case nearCursorOrLast
}

// Borderless floating NSPanel that accepts keyboard input without ghost titlebar insets.
final class TranslatorPanel: NSPanel {
    var onEscapePressed: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onEscapePressed?()
    }
}

// Manages the macOS menu bar icon and borderless adaptive-height floating panel.
@MainActor
final class FloatingPanelController: NSObject, NSWindowDelegate {
    static let panelWidth: CGFloat = 400
    static let minPanelHeight: CGFloat = 84
    static let maxPanelHeight: CGFloat = 500
    private static let menuBarGap: CGFloat = 0

    private var statusItem: NSStatusItem?
    private var panel: TranslatorPanel?
    private var statusMenu: NSMenu?

    private var isProgrammaticFrameChange = false
    private var hasUserDraggedPanel = false
    private var lastManualOrigin: NSPoint?
    private var desiredHeight: CGFloat = 132
    private var pendingHeightWorkItem: DispatchWorkItem?

    var isPinned: Bool = false {
        didSet {
            panel?.hidesOnDeactivate = false
            panel?.level = isPinned ? .floating : .popUpMenu
        }
    }

    var onOpenSettings: (() -> Void)?
    var onCheckForUpdates: (() -> Void)?
    var onQuit: (() -> Void)?

    private var openMenuItem: NSMenuItem?
    private var settingsMenuItem: NSMenuItem?
    private var checkUpdatesMenuItem: NSMenuItem?
    private var quitMenuItem: NSMenuItem?

    func setup<Content: View>(rootView: Content) {
        setupStatusItem()
        setupPanel(rootView: rootView)
    }

    func toggleFromStatusItem() {
        guard let panel else { return }
        if panel.isVisible {
            hide()
        } else {
            show(placement: .belowStatusItem)
        }
    }

    func toggleFromHotkey() {
        guard let panel else { return }
        if panel.isVisible && panel.isKeyWindow {
            hide()
        } else {
            show(placement: .nearCursorOrLast)
        }
    }

    func show(placement: PanelPlacement) {
        guard let panel else { return }
        position(panel, placement: placement)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        focusTextView(in: panel.contentView, panel: panel)
    }

    private func focusTextView(in view: NSView?, panel: NSPanel) {
        guard let view else { return }
        if let textView = view as? NSTextView {
            panel.makeFirstResponder(textView)
            return
        }
        for subview in view.subviews {
            focusTextView(in: subview, panel: panel)
        }
    }

    func hide() {
        panel?.orderOut(nil)
    }

    // Keeps the panel's top edge locked under the menu bar while height adapts downward to content.
    // Defers setFrame to the next main runloop turn to avoid AppKit display-cycle re-entrancy crashes.
    func updateContentHeight(_ rawHeight: CGFloat) {
        let targetHeight = min(max(ceil(rawHeight), Self.minPanelHeight), Self.maxPanelHeight)
        desiredHeight = targetHeight

        pendingHeightWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.applyDesiredHeightIfNeeded()
        }
        pendingHeightWorkItem = work
        DispatchQueue.main.async(execute: work)
    }

    private func applyDesiredHeightIfNeeded() {
        guard let panel else { return }
        let targetHeight = desiredHeight
        let currentFrame = panel.frame
        guard abs(currentFrame.height - targetHeight) > 0.5 else { return }

        let lockedTopY = currentFrame.maxY
        var nextOriginY = lockedTopY - targetHeight
        if let visible = (panel.screen ?? NSScreen.main)?.visibleFrame {
            nextOriginY = max(visible.minY + 8, nextOriginY)
        }

        let nextFrame = NSRect(
            x: currentFrame.origin.x,
            y: nextOriginY,
            width: Self.panelWidth,
            height: targetHeight
        )
        applyFrameProgrammatically(nextFrame, to: panel)
    }

    // MARK: - Private Setup

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = Self.makeDoodlePancakeStatusIcon()
            button.toolTip = "Pancake"
            button.target = self
            button.action = #selector(handleStatusButtonClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        let menu = NSMenu()
        let openItem = NSMenuItem(title: "Open Pancake", action: #selector(openFromMenu), keyEquivalent: "")
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        let updatesItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkUpdatesFromMenu), keyEquivalent: "")
        let quitItem = NSMenuItem(title: "Quit Pancake", action: #selector(quitFromMenu), keyEquivalent: "q")

        menu.addItem(openItem)
        menu.addItem(settingsItem)
        menu.addItem(updatesItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)
        for menuItem in menu.items {
            menuItem.target = self
        }

        self.openMenuItem = openItem
        self.settingsMenuItem = settingsItem
        self.checkUpdatesMenuItem = updatesItem
        self.quitMenuItem = quitItem
        self.statusMenu = menu
        self.statusItem = item
    }

    func updateMenuLanguage(_ language: AppLanguage) {
        openMenuItem?.title = L10n.text("打开 Pancake", en: "Open Pancake", language: language)
        settingsMenuItem?.title = L10n.text("设置…", en: "Settings…", language: language)
        checkUpdatesMenuItem?.title = L10n.text("检查更新…", en: "Check for Updates…", language: language)
        quitMenuItem?.title = L10n.text("退出 Pancake", en: "Quit Pancake", language: language)
    }

    private func setupPanel<Content: View>(rootView: Content) {
        let initialRect = NSRect(x: 0, y: 0, width: Self.panelWidth, height: desiredHeight)
        let containerView = NSView(frame: initialRect)
        containerView.autoresizingMask = [.width, .height]

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        hostingView.frame = containerView.bounds
        hostingView.autoresizingMask = [.width, .height]
        containerView.addSubview(hostingView)

        let panel = TranslatorPanel(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = containerView
        panel.delegate = self
        panel.onEscapePressed = { [weak self] in
            self?.hide()
        }

        self.panel = panel
    }

    private func position(_ panel: NSPanel, placement: PanelPlacement) {
        let size = NSSize(width: Self.panelWidth, height: desiredHeight)
        switch placement {
        case .belowStatusItem:
            hasUserDraggedPanel = false
            if let button = statusItem?.button, let buttonWindow = button.window {
                let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
                let screen = buttonWindow.screen ?? NSScreen.main
                let menuBarBottomY = screen?.visibleFrame.maxY ?? buttonWindow.frame.minY
                let desiredX = buttonFrame.midX - size.width / 2
                let desiredY = menuBarBottomY - size.height - Self.menuBarGap
                let origin = clampedForStatusBar(
                    NSPoint(x: desiredX, y: desiredY),
                    size: size,
                    in: screen
                )
                applyFrameProgrammatically(NSRect(origin: origin, size: size), to: panel)
                return
            }
            positionNearCursor(panel)

        case .nearCursorOrLast:
            if hasUserDraggedPanel, let lastManualOrigin {
                let screen = NSScreen.screens.first { $0.visibleFrame.contains(lastManualOrigin) } ?? NSScreen.main
                let origin = clampedAnywhere(lastManualOrigin, size: size, in: screen)
                applyFrameProgrammatically(NSRect(origin: origin, size: size), to: panel)
            } else {
                positionNearCursor(panel)
            }
        }
    }

    private func positionNearCursor(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let size = panel.frame.size
        let desiredOrigin = NSPoint(
            x: mouse.x - size.width / 2,
            y: mouse.y - size.height - 14
        )
        let origin = clampedAnywhere(desiredOrigin, size: size, in: screen)
        applyFrameProgrammatically(NSRect(origin: origin, size: size), to: panel)
    }

    private func clampedForStatusBar(_ origin: NSPoint, size: NSSize, in screen: NSScreen?) -> NSPoint {
        guard let visible = screen?.visibleFrame else { return origin }
        let edgeMargin: CGFloat = 8
        let minX = visible.minX + edgeMargin
        let maxX = max(minX, visible.maxX - size.width - edgeMargin)
        let clampedX = min(max(origin.x, minX), maxX)
        let clampedY = max(visible.minY + edgeMargin, origin.y)
        return NSPoint(x: clampedX, y: clampedY)
    }

    private func clampedAnywhere(_ origin: NSPoint, size: NSSize, in screen: NSScreen?) -> NSPoint {
        guard let visible = screen?.visibleFrame else { return origin }
        let margin: CGFloat = 10
        let minX = visible.minX + margin
        let maxX = max(minX, visible.maxX - size.width - margin)
        let minY = visible.minY + margin
        let maxY = max(minY, visible.maxY - size.height - Self.menuBarGap)
        return NSPoint(
            x: min(max(origin.x, minX), maxX),
            y: min(max(origin.y, minY), maxY)
        )
    }

    private func applyFrameProgrammatically(_ frame: NSRect, to panel: NSPanel) {
        isProgrammaticFrameChange = true
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
        isProgrammaticFrameChange = false
    }

    // MARK: - Actions & NSWindowDelegate

    @objc private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            toggleFromStatusItem()
            return
        }
        if event.type == .rightMouseUp {
            guard let statusItem, let statusMenu else { return }
            statusItem.menu = statusMenu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            toggleFromStatusItem()
        }
    }

    @objc private func openFromMenu() {
        show(placement: .belowStatusItem)
    }

    @objc private func openSettingsFromMenu() {
        hide()
        onOpenSettings?()
    }

    @objc private func checkUpdatesFromMenu() {
        hide()
        onCheckForUpdates?()
    }

    @objc private func quitFromMenu() {
        onQuit?()
    }

    func windowDidMove(_ notification: Notification) {
        guard !isProgrammaticFrameChange, let panel, panel.isVisible else { return }
        hasUserDraggedPanel = true
        lastManualOrigin = panel.frame.origin
    }

    func windowDidResignKey(_ notification: Notification) {
        if !isPinned {
            hide()
        }
    }

    // Flat top-down hand-drawn single pancake with toasted spots for the macOS menu bar.
    private static func makeDoodlePancakeStatusIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            // Slightly organic hand-drawn round pancake outline
            let rim = NSBezierPath()
            rim.lineWidth = 1.55
            rim.lineCapStyle = .round
            rim.lineJoinStyle = .round
            rim.move(to: NSPoint(x: 9.0, y: 15.6))
            rim.curve(
                to: NSPoint(x: 15.5, y: 9.2),
                controlPoint1: NSPoint(x: 13.0, y: 15.8),
                controlPoint2: NSPoint(x: 15.9, y: 12.8)
            )
            rim.curve(
                to: NSPoint(x: 9.1, y: 2.5),
                controlPoint1: NSPoint(x: 15.3, y: 5.2),
                controlPoint2: NSPoint(x: 12.6, y: 2.3)
            )
            rim.curve(
                to: NSPoint(x: 2.5, y: 9.0),
                controlPoint1: NSPoint(x: 5.3, y: 2.6),
                controlPoint2: NSPoint(x: 2.3, y: 5.5)
            )
            rim.curve(
                to: NSPoint(x: 9.0, y: 15.6),
                controlPoint1: NSPoint(x: 2.6, y: 12.7),
                controlPoint2: NSPoint(x: 5.4, y: 15.4)
            )
            rim.close()
            rim.stroke()

            // Three clean hand-drawn diagonal toasted grill scratch lines
            let scratches: [(NSPoint, NSPoint, NSPoint)] = [
                (NSPoint(x: 5.8, y: 11.1), NSPoint(x: 8.4, y: 12.1), NSPoint(x: 10.6, y: 12.9)),
                (NSPoint(x: 5.2, y: 7.9), NSPoint(x: 9.0, y: 9.4), NSPoint(x: 12.7, y: 10.7)),
                (NSPoint(x: 7.1, y: 5.4), NSPoint(x: 9.8, y: 6.4), NSPoint(x: 12.2, y: 7.5))
            ]
            for (start, mid, end) in scratches {
                let line = NSBezierPath()
                line.lineWidth = 1.25
                line.lineCapStyle = .round
                line.move(to: start)
                line.curve(to: end, controlPoint1: mid, controlPoint2: mid)
                line.stroke()
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}
