import AppKit
import Carbon
import Foundation

/// Global Carbon hotkey manager:
/// - ⌥ Space: Summon Loom Radial Command Ring at cursor
/// - ⌃⌥ ← / → / ↑ / ↓ / Return / C: Vorssaint Window Snap chords
@MainActor
final class HotkeyService {
    enum ShortcutID: UInt32 {
        case summonRing = 1
        case snapLeft = 2
        case snapRight = 3
        case snapTop = 4
        case snapBottom = 5
        case snapMaximize = 6
        case snapCenter = 7
        case toggleIsland = 8
    }

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var doubleOptionMonitor: Any?
    private var lastOptionTap: Date?
    private var wasOptionDown = false

    private static var activeCallback: (@MainActor (ShortcutID) -> Void)?

    func registerAll(onTrigger: @escaping @MainActor (ShortcutID) -> Void) {
        unregisterAll()
        Self.activeCallback = onTrigger

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var hkID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hkID
                )
                if err == noErr, let shortcut = ShortcutID(rawValue: hkID.id) {
                    Task { @MainActor in
                        HotkeyService.activeCallback?(shortcut)
                    }
                }
                return noErr
            },
            1,
            &eventSpec,
            nil,
            &eventHandlerRef
        )

        guard status == noErr else { return }

        let sig: OSType = 0x4C4D4258 // 'LMBX'
        let bindings: [(ShortcutID, UInt32, UInt32)] = [
            (.summonRing, UInt32(kVK_Space), UInt32(optionKey)),
            (.toggleIsland, UInt32(kVK_ANSI_I), UInt32(optionKey | shiftKey)),
            (.snapLeft, UInt32(kVK_LeftArrow), UInt32(controlKey | optionKey)),
            (.snapRight, UInt32(kVK_RightArrow), UInt32(controlKey | optionKey)),
            (.snapTop, UInt32(kVK_UpArrow), UInt32(controlKey | optionKey)),
            (.snapBottom, UInt32(kVK_DownArrow), UInt32(controlKey | optionKey)),
            (.snapMaximize, UInt32(kVK_Return), UInt32(controlKey | optionKey)),
            (.snapCenter, UInt32(kVK_ANSI_C), UInt32(controlKey | optionKey))
        ]

        for (id, keyCode, mods) in bindings {
            var ref: EventHotKeyRef?
            let hkID = EventHotKeyID(signature: sig, id: id.rawValue)
            if RegisterEventHotKey(keyCode, mods, hkID, GetApplicationEventTarget(), 0, &ref) == noErr,
               let validRef = ref {
                hotKeyRefs.append(validRef)
            }
        }

        // Also listen for quick Double-Tap Option (⌥⌥) like Luma Ring's effortless trigger!
        doubleOptionMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor in
                self?.handleFlagsChanged(event)
            }
        }
    }

    private func handleFlagsChanged(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isOnlyOption = flags == .option
        if isOnlyOption && !wasOptionDown {
            wasOptionDown = true
            let now = Date()
            if let prev = lastOptionTap, now.timeIntervalSince(prev) < 0.34 {
                lastOptionTap = nil
                Self.activeCallback?(.summonRing)
            } else {
                lastOptionTap = now
            }
        } else if flags.isEmpty {
            wasOptionDown = false
        } else if !isOnlyOption {
            wasOptionDown = false
            lastOptionTap = nil
        }
    }

    func unregisterAll() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let h = eventHandlerRef {
            RemoveEventHandler(h)
            eventHandlerRef = nil
        }
        if let m = doubleOptionMonitor {
            NSEvent.removeMonitor(m)
            doubleOptionMonitor = nil
        }
    }
}
