import AppKit
import LoomBxCore
import SwiftUI

@main
struct LoomBxMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = LoomBxAppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class LoomBxAppDelegate: NSObject, NSApplicationDelegate {
    private var state: AppState!
    private var ringController: RadialRingPanelController!
    private var islandController: NotchIslandPanelController!
    private var studioWindow: NSWindow?
    private var statusItem: NSStatusItem!
    private var statusPopover: NSPopover!

    func applicationDidFinishLaunching(_ notification: Notification) {
        state = AppState()
        NSApp.setActivationPolicy(state.hideDockIcon ? .accessory : .regular)

        ringController = RadialRingPanelController(state: state)
        islandController = NotchIslandPanelController(state: state)

        state.onRequestShowRing = { [weak self] in
            self?.ringController.showAtCursor()
        }
        state.onRequestHideRing = { [weak self] in
            self?.ringController.hide()
        }
        state.onRequestOpenStudio = { [weak self] section in
            self?.openStudio(section: section)
        }
        state.onRequestSyncIslandVisibility = { [weak self] visible in
            self?.islandController.setVisible(visible)
        }

        setupMenuBarItem()
        setupMainMenu()
        state.registerGlobalHotkeys()

        if state.isModuleEnabled(.notchIsland) {
            islandController.setVisible(true)
        }

        // Open LoomBx Studio on launch so user immediately experiences the full dashboard
        openStudio(section: .overview)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openStudio(section: .overview)
        }
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        // Support dragging files onto LoomBx.app icon in Dock OR loombx:// deep links!
        let fileURLs = urls.filter(\.isFileURL)
        if !fileURLs.isEmpty {
            state.summonRingAtCursor(files: fileURLs, inspectFinder: false)
            return
        }
        if let first = urls.first, first.scheme == "loombx" {
            switch first.host {
            case "ring": state.summonRingAtCursor(inspectFinder: true)
            case "studio": openStudio(section: .overview)
            case "island":
                withAnimation(LoomDesign.fluidSpring) { state.isIslandExpanded.toggle() }
            default: openStudio(section: .overview)
            }
        }
    }

    private func setupMenuBarItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            let img = NSImage(systemSymbolName: "cube.transparent.fill", accessibilityDescription: "LoomBx")
            img?.isTemplate = true
            btn.image = img
            btn.action = #selector(toggleStatusPopover(_:))
            btn.target = self
        }

        statusPopover = NSPopover()
        statusPopover.behavior = .transient
        statusPopover.animates = true
        statusPopover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(state: state) { [weak self] in
                self?.statusPopover.performClose(nil)
            }
        )
    }

    @objc private func toggleStatusPopover(_ sender: Any?) {
        guard let btn = statusItem.button else { return }
        if statusPopover.isShown {
            statusPopover.performClose(sender)
        } else {
            statusPopover.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY)
            statusPopover.contentViewController?.view.window?.makeKey()
        }
    }

    private func openStudio(section: StudioSection) {
        state.selectedSection = section
        if studioWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1000, height: 660),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.title = "LoomBx Studio"
            win.titlebarAppearsTransparent = true
            win.titleVisibility = .hidden
            win.isOpaque = false
            win.backgroundColor = .clear
            win.isReleasedWhenClosed = false
            win.center()
            win.contentView = NSHostingView(rootView: StudioDashboardView(state: state))
            studioWindow = win
        }
        studioWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Open LoomBx Studio", action: #selector(menuOpenStudio), keyEquivalent: ",")
        appMenu.addItem(withTitle: "Summon Radial Ring", action: #selector(menuSummonRing), keyEquivalent: "r")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit LoomBx", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func menuOpenStudio() {
        openStudio(section: .overview)
    }

    @objc private func menuSummonRing() {
        state.summonRingAtCursor(inspectFinder: true)
    }
}
