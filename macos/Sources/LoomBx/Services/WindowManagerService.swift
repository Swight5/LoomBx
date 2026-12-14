import AppKit
import ApplicationServices
import Foundation
import LoomBxCore

public enum WindowSnapPreset: String, CaseIterable, Identifiable, Sendable {
    case leftHalf = "Left Half"
    case rightHalf = "Right Half"
    case topHalf = "Top Half"
    case bottomHalf = "Bottom Half"
    case topLeft = "Top Left"
    case topRight = "Top Right"
    case bottomLeft = "Bottom Left"
    case bottomRight = "Bottom Right"
    case center = "Studio Center"
    case maximize = "Maximize"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .leftHalf: "rectangle.lefthalf.filled"
        case .rightHalf: "rectangle.righthalf.filled"
        case .topHalf: "rectangle.tophalf.filled"
        case .bottomHalf: "rectangle.bottomhalf.filled"
        case .topLeft: "rectangle.inset.topleft.filled"
        case .topRight: "rectangle.inset.topright.filled"
        case .bottomLeft: "rectangle.inset.bottomleft.filled"
        case .bottomRight: "rectangle.inset.bottomright.filled"
        case .center: "rectangle.center.inset.filled"
        case .maximize: "arrow.up.left.and.arrow.down.right"
        }
    }
}

/// Vorssaint-style native Accessibility window layout snapper.
@MainActor
final class WindowManagerService {
    var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    func requestAccessibilityPermission() {
        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let opts = [promptKey: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    /// Snaps the frontmost non-LoomBx window to the requested screen layout preset.
    @discardableResult
    func snapFrontmostWindow(to preset: WindowSnapPreset, gap: CGFloat = 8) -> (ok: Bool, message: String) {
        guard hasAccessibilityPermission else {
            requestAccessibilityPermission()
            return (false, "Grant Accessibility permission in System Settings → Privacy & Security to snap windows.")
        }

        // Prefer frontmost application; if LoomBx itself is frontmost, snap the previously active app if possible
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let targetApp: NSRunningApplication?
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != selfPID {
            targetApp = front
        } else {
            targetApp = NSWorkspace.shared.runningApplications.first {
                $0.activationPolicy == .regular && $0.processIdentifier != selfPID && !$0.isHidden
            }
        }

        guard let app = targetApp else {
            return (false, "No external application window available to snap.")
        }

        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        var focusedRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &focusedRef)
        guard err == .success, let windowObj = focusedRef else {
            return (false, "Could not inspect window for \(app.localizedName ?? "App").")
        }
        let window = windowObj as! AXUIElement

        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            return (false, "No display found.")
        }

        // Convert AppKit visibleFrame (bottom-left origin) to Accessibility screen coords (top-left origin)
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let vis = screen.visibleFrame
        let axTop = primaryHeight - (vis.origin.y + vis.height)
        let axBounds = CGRect(x: vis.origin.x, y: axTop, width: vis.width, height: vis.height).insetBy(dx: gap, dy: gap)

        let targetRect = frame(for: preset, in: axBounds, gap: gap)
        var pos = CGPoint(x: targetRect.origin.x, y: targetRect.origin.y)
        var size = CGSize(width: targetRect.width, height: targetRect.height)

        if let posVal = AXValueCreate(.cgPoint, &pos) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, posVal)
        }
        if let sizeVal = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeVal)
        }
        return (true, "Snapped \(app.localizedName ?? "Window") → \(preset.rawValue)")
    }

    private func frame(for preset: WindowSnapPreset, in r: CGRect, gap: CGFloat) -> CGRect {
        let halfW = (r.width - gap) / 2
        let halfH = (r.height - gap) / 2
        switch preset {
        case .leftHalf:
            return CGRect(x: r.minX, y: r.minY, width: halfW, height: r.height)
        case .rightHalf:
            return CGRect(x: r.minX + halfW + gap, y: r.minY, width: halfW, height: r.height)
        case .topHalf:
            return CGRect(x: r.minX, y: r.minY, width: r.width, height: halfH)
        case .bottomHalf:
            return CGRect(x: r.minX, y: r.minY + halfH + gap, width: r.width, height: halfH)
        case .topLeft:
            return CGRect(x: r.minX, y: r.minY, width: halfW, height: halfH)
        case .topRight:
            return CGRect(x: r.minX + halfW + gap, y: r.minY, width: halfW, height: halfH)
        case .bottomLeft:
            return CGRect(x: r.minX, y: r.minY + halfH + gap, width: halfW, height: halfH)
        case .bottomRight:
            return CGRect(x: r.minX + halfW + gap, y: r.minY + halfH + gap, width: halfW, height: halfH)
        case .center:
            let w = r.width * 0.72
            let h = r.height * 0.78
            return CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h)
        case .maximize:
            return r
        }
    }
}
