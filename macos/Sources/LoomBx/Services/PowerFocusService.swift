import AppKit
import Foundation
import IOKit.pwr_mgt

/// Native macOS sleep prevention (IOKit IOPMAssertion) and Focus sprint utilities.
@MainActor
final class PowerFocusService {
    private var assertionID: IOPMAssertionID = 0
    private(set) var isKeepAwakeActive = false
    private(set) var keepAwakeEndDate: Date?
    private var keepAwakeTimer: Timer?

    func toggleKeepAwake(durationMinutes: Int? = nil) -> Bool {
        if isKeepAwakeActive {
            disableKeepAwake()
            return false
        } else {
            return enableKeepAwake(durationMinutes: durationMinutes)
        }
    }

    @discardableResult
    func enableKeepAwake(durationMinutes: Int? = nil) -> Bool {
        disableKeepAwake()
        let reason = "LoomBx Keep Awake Active" as CFString
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )
        guard result == kIOReturnSuccess else { return false }
        isKeepAwakeActive = true
        if let mins = durationMinutes, mins > 0 {
            let end = Date().addingTimeInterval(TimeInterval(mins * 60))
            keepAwakeEndDate = end
            keepAwakeTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(mins * 60), repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.disableKeepAwake()
                }
            }
        } else {
            keepAwakeEndDate = nil
        }
        return true
    }

    func disableKeepAwake() {
        keepAwakeTimer?.invalidate()
        keepAwakeTimer = nil
        if isKeepAwakeActive {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
            isKeepAwakeActive = false
            keepAwakeEndDate = nil
        }
    }

    /// Toggles macOS system Dark / Light mode locally via System Events AppleScript
    func toggleSystemAppearance() {
        let script = """
        tell application "System Events"
            tell appearance preferences
                set dark mode to not dark mode
            end tell
        end tell
        """
        Task.detached(priority: .userInitiated) {
            var error: NSDictionary?
            if let appleScript = NSAppleScript(source: script) {
                appleScript.executeAndReturnError(&error)
            }
        }
    }

    deinit {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
        }
    }
}
