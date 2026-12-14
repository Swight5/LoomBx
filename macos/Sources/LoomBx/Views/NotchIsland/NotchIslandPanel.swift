import AppKit
import SwiftUI

/// Hardware notch-hugging floating NSPanel implementing LoomBx's Atoll-style Dynamic Island.
/// Automatically positions flush with the MacBook notch (or top-center on external monitors).
@MainActor
final class NotchIslandPanelController {
    private let panel: NSPanel
    private let state: AppState

    private let maxWidth: CGFloat = 560
    private let maxHeight: CGFloat = 290

    init(state: AppState) {
        self.state = state

        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: maxWidth, height: maxHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        // Status bar level + 1 lets it hug the physical notch cleanly above the menu bar
        p.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.isMovable = false
        p.hidesOnDeactivate = false
        p.acceptsMouseMovedEvents = true
        p.ignoresMouseEvents = false

        let hosting = NSHostingView(rootView: NotchIslandView(state: state))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        p.contentView = hosting

        self.panel = p
        reposition()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reposition() }
        }
    }

    func reposition() {
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main ?? NSScreen.screens.first else {
            return
        }
        let frame = screen.frame
        let x = frame.midX - maxWidth / 2
        let y = frame.maxY - maxHeight
        panel.setFrame(NSRect(x: x, y: y, width: maxWidth, height: maxHeight), display: true)
    }

    func setVisible(_ visible: Bool) {
        if visible {
            reposition()
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }
}
