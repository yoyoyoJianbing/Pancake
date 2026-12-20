import AppKit
import SwiftUI

enum PanelPlacement {
    case belowStatusItem
    case nearCursorOrLast
}

// Borderless floating NSPanel that accepts keyboard input and never fights custom placement.
final class TranslatorPanel: NSPanel {
    var onEscapePressed: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onEscapePressed?()
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

// Flipped container NSView so y=0 stays glued to the top edge during smooth height animations.
class TopPinnedContainerView: NSView {
    override var isFlipped: Bool { true }
}

// Transparent canvas container that forwards hits inside the active card and passes clicks outside through.
final class PassThroughContainerView: TopPinnedContainerView {
    var activeCardRect: NSRect = .zero

    override func hitTest(_ point: NSPoint) -> NSView? {
        let localPoint = convert(point, from: superview)
        guard activeCardRect.contains(localPoint) else { return nil }
        return super.hitTest(point)
    }
}

// Manages the macOS menu bar icon and fixed-canvas transparent panel with pure GPU SwiftUI height animations.
@MainActor
final class FloatingPanelController: NSObject, NSWindowDelegate {
    static let cardWidth: CGFloat = 416
    static let minCardHeight: CGFloat = 96
    static let maxCardHeight: CGFloat = 470
    static let horizontalShadowPad: CGFloat = 20
    static let bottomShadowPad: CGFloat = 28

    static var windowWidth: CGFloat { cardWidth + horizontalShadowPad * 2 }
    static var windowHeight: CGFloat { maxCardHeight + bottomShadowPad }

    private var statusItem: NSStatusItem?
    private var panel: TranslatorPanel?
    private var containerView: PassThroughContainerView?
    private var statusMenu: NSMenu?

    private var openMenuItem: NSMenuItem?
    private var settingsMenuItem: NSMenuItem?
    private var checkUpdatesMenuItem: NSMenuItem?
    private var quitMenuItem: NSMenuItem?

    private var isProgrammaticFrameChange = false
    private var hasUserDraggedPanel = false
    private var lastManualOrigin: NSPoint?
    private var activeCardHeight: CGFloat = 94

    var isPinned: Bool = false {
        didSet {
            panel?.hidesOnDeactivate = false
            panel?.level = isPinned ? .floating : .popUpMenu
        }
    }

    var onOpenSettings: (() -> Void)?
    var onCheckForUpdates: (() -> Void)?
    var onQuit: (() -> Void)?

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

    // Updates only the interactive hit-test rect; the visual card height animates 100% on GPU inside SwiftUI.
    func updateContentHeight(_ rawHeight: CGFloat) {
        let clamped = min(max(ceil(rawHeight), Self.minCardHeight), Self.maxCardHeight)
        activeCardHeight = clamped
        containerView?.activeCardRect = NSRect(
            x: Self.horizontalShadowPad,
            y: 0,
            width: Self.cardWidth,
            height: clamped
        )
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
        let canvasRect = NSRect(x: 0, y: 0, width: Self.windowWidth, height: Self.windowHeight)
        let container = PassThroughContainerView(frame: canvasRect)
        container.autoresizingMask = [.width, .height]
        container.activeCardRect = NSRect(
            x: Self.horizontalShadowPad,
            y: 0,
            width: Self.cardWidth,
            height: activeCardHeight
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        hostingView.safeAreaRegions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: container.topAnchor),
            hostingView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            hostingView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let panel = TranslatorPanel(
            contentRect: canvasRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        // Shadow is rendered inside SwiftUI so it animates in lockstep with the card at 120fps
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = container
        panel.delegate = self
        panel.onEscapePressed = { [weak self] in
            self?.hide()
        }

        self.containerView = container
        self.panel = panel
    }

    private func position(_ panel: NSPanel, placement: PanelPlacement) {
        let size = NSSize(width: Self.windowWidth, height: Self.windowHeight)
        switch placement {
        case .belowStatusItem:
            hasUserDraggedPanel = false
            if let button = statusItem?.button, let buttonWindow = button.window {
                let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
                let screen = buttonWindow.screen ?? NSScreen.main
                let menuBarBottomY = screen?.visibleFrame.maxY ?? buttonWindow.frame.minY
                let desiredX = buttonFrame.midX - size.width / 2
                let desiredY = menuBarBottomY - size.height
                let origin = clampedForStatusBar(NSPoint(x: desiredX, y: desiredY), in: screen)
                applyFrameProgrammatically(NSRect(origin: origin, size: size), to: panel)
                return
            }
            positionNearCursor(panel)

        case .nearCursorOrLast:
            if hasUserDraggedPanel, let lastManualOrigin {
                let screen = NSScreen.screens.first { $0.visibleFrame.contains(lastManualOrigin) } ?? NSScreen.main
                let origin = clampedAnywhere(lastManualOrigin, in: screen)
                applyFrameProgrammatically(NSRect(origin: origin, size: size), to: panel)
            } else {
                positionNearCursor(panel)
            }
        }
    }

    private func positionNearCursor(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let size = NSSize(width: Self.windowWidth, height: Self.windowHeight)
        let desiredOrigin = NSPoint(
            x: mouse.x - size.width / 2,
            y: mouse.y - size.height - 10
        )
        let origin = clampedAnywhere(desiredOrigin, in: screen)
        applyFrameProgrammatically(NSRect(origin: origin, size: size), to: panel)
    }

    private func clampedForStatusBar(_ origin: NSPoint, in screen: NSScreen?) -> NSPoint {
        guard let visible = screen?.visibleFrame else { return origin }
        let edgeMargin: CGFloat = 8
        let minX = visible.minX + edgeMargin - Self.horizontalShadowPad
        let maxX = max(minX, visible.maxX - Self.cardWidth - edgeMargin - Self.horizontalShadowPad)
        let clampedX = min(max(origin.x, minX), maxX)
        return NSPoint(x: clampedX, y: origin.y)
    }

    private func clampedAnywhere(_ origin: NSPoint, in screen: NSScreen?) -> NSPoint {
        guard let visible = screen?.visibleFrame else { return origin }
        let margin: CGFloat = 10
        let minX = visible.minX + margin - Self.horizontalShadowPad
        let maxX = max(minX, visible.maxX - Self.cardWidth - margin - Self.horizontalShadowPad)
        // Clamp using the active card's top & bottom rather than the full transparent overhang
        let maxTopY = visible.maxY
        let minTopY = visible.minY + activeCardHeight + margin
        let currentTopY = origin.y + Self.windowHeight
        let clampedTopY = min(max(currentTopY, minTopY), maxTopY)
        return NSPoint(
            x: min(max(origin.x, minX), maxX),
            y: clampedTopY - Self.windowHeight
        )
    }

    private func applyFrameProgrammatically(_ frame: NSRect, to panel: NSPanel) {
        isProgrammaticFrameChange = true
        panel.setFrame(frame, display: true)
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

    // Solid negative-space knockout pancake glyph matching native macOS filled menu bar icons.
    private static func makeDoodlePancakeStatusIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }

            // Solid slightly organic pancake silhouette (~14.6pt optical diameter)
            let disc = NSBezierPath()
            disc.move(to: NSPoint(x: 9.0, y: 16.3))
            disc.curve(
                to: NSPoint(x: 16.2, y: 9.2),
                controlPoint1: NSPoint(x: 13.4, y: 16.5),
                controlPoint2: NSPoint(x: 16.6, y: 13.1)
            )
            disc.curve(
                to: NSPoint(x: 9.1, y: 1.7),
                controlPoint1: NSPoint(x: 16.0, y: 4.8),
                controlPoint2: NSPoint(x: 13.0, y: 1.5)
            )
            disc.curve(
                to: NSPoint(x: 1.8, y: 9.0),
                controlPoint1: NSPoint(x: 4.9, y: 1.8),
                controlPoint2: NSPoint(x: 1.6, y: 5.1)
            )
            disc.curve(
                to: NSPoint(x: 9.0, y: 16.3),
                controlPoint1: NSPoint(x: 1.9, y: 13.1),
                controlPoint2: NSPoint(x: 5.0, y: 16.1)
            )
            disc.close()
            NSColor.black.setFill()
            disc.fill()

            // Punch out three crisp diagonal toasted grill lines via negative-space clear blend
            cg.saveGState()
            cg.setBlendMode(.clear)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.setLineWidth(1.55)

            let scratches: [(CGPoint, CGPoint, CGPoint)] = [
                (CGPoint(x: 5.5, y: 11.4), CGPoint(x: 8.1, y: 12.5), CGPoint(x: 10.6, y: 13.3)),
                (CGPoint(x: 4.7, y: 7.7), CGPoint(x: 9.0, y: 9.2), CGPoint(x: 13.3, y: 10.6)),
                (CGPoint(x: 7.4, y: 4.8), CGPoint(x: 10.0, y: 5.7), CGPoint(x: 12.5, y: 6.7))
            ]
            for (start, ctrl, end) in scratches {
                cg.beginPath()
                cg.move(to: start)
                cg.addQuadCurve(to: end, control: ctrl)
                cg.strokePath()
            }
            cg.restoreGState()

            return true
        }
        image.isTemplate = true
        return image
    }
}
