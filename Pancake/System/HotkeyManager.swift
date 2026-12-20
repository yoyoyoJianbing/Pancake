import Carbon.HIToolbox
import Foundation

enum HotkeyAction: UInt32, Sendable {
    case togglePanel = 1
    case translateSelection = 2
}

// Registers system-wide macOS hotkeys via Carbon EventHotKey without requiring Accessibility permission.
@MainActor
final class HotkeyManager {
    private let signature: OSType = 0x504E434B // "PNCK"
    private nonisolated(unsafe) var hotKeyRefs: [HotkeyAction: EventHotKeyRef] = [:]
    private nonisolated(unsafe) var eventHandlerRef: EventHandlerRef?
    private var actionHandler: ((HotkeyAction) -> Void)?

    init() {
        installEventHandler()
    }

    deinit {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    func configure(
        togglePanel: HotkeyShortcut,
        translateSelection: HotkeyShortcut,
        onTrigger: @escaping (HotkeyAction) -> Void
    ) {
        self.actionHandler = onTrigger
        unregisterAll()
        register(togglePanel, for: .togglePanel)
        register(translateSelection, for: .translateSelection)
    }

    private func register(_ shortcut: HotkeyShortcut, for action: HotkeyAction) {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: signature, id: action.rawValue)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let hotKeyRef {
            hotKeyRefs[action] = hotKeyRef
        }
    }

    private func unregisterAll() {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func installEventHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, event, userData -> OSStatus in
                guard let userData, let event else { return noErr }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr,
                      let action = HotkeyAction(rawValue: hotKeyID.id) else {
                    return noErr
                }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in
                    manager.actionHandler?(action)
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPointer,
            &eventHandlerRef
        )
    }
}
