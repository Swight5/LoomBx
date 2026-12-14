import AppKit
import SwiftUI

/// Floating borderless, translucent NSPanel that summons the Loom Radial Command Ring
/// directly centered around the cursor, supports drag-and-drop files, and dismisses cleanly.
@MainActor
final class RadialRingPanelController {
    private let panel: KeyableRingPanel
    private let state: AppState
    private var clickOutsideMonitor: Any?
    private var escapeMonitor: Any?

    private let panelSize = CGSize(width: 440, height: 470)

    init(state: AppState) {
        self.state = state
        let p = KeyableRingPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.isMovableByWindowBackground = false
        p.hidesOnDeactivate = false
        p.acceptsMouseMovedEvents = true

        let hosting = NSHostingView(rootView: RadialRingView(state: state))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        p.contentView = hosting

        self.panel = p
    }

    func showAtCursor() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        var origin = CGPoint(x: mouse.x - panelSize.width / 2, y: mouse.y - panelSize.height / 2)

        if let visible = screen?.visibleFrame {
            origin.x = max(visible.minX + 12, min(origin.x, visible.maxX - panelSize.width - 12))
            origin.y = max(visible.minY + 12, min(origin.y, visible.maxY - panelSize.height - 12))
        }

        panel.setFrame(NSRect(origin: origin, size: panelSize), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        installDismissMonitors()
    }

    func hide() {
        removeDismissMonitors()
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                self?.panel.orderOut(nil)
            }
        })
    }

    private func installDismissMonitors() {
        removeDismissMonitors()
        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.state.isRingVisible else { return }
                let loc = NSEvent.mouseLocation
                if !self.panel.frame.contains(loc) {
                    self.state.dismissRing()
                }
            }
        }
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                Task { @MainActor in self?.state.dismissRing() }
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let m = clickOutsideMonitor { NSEvent.removeMonitor(m); clickOutsideMonitor = nil }
        if let e = escapeMonitor { NSEvent.removeMonitor(e); escapeMonitor = nil }
    }
}

final class KeyableRingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
