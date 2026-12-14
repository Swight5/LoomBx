import AppKit
import Foundation
import LoomBxCore
import Observation
import ServiceManagement
import SwiftUI

enum IslandTab: String, CaseIterable, Identifiable {
    case media = "Media"
    case shelf = "Shelf"
    case stats = "Stats"
    case focus = "Focus"

    var id: String { rawValue }
    var sfSymbol: String {
        switch self {
        case .media: "music.note"
        case .shelf: "tray.and.arrow.down.fill"
        case .stats: "waveform.path.ecg"
        case .focus: "sparkles"
        }
    }
}

enum StudioSection: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case ringStudio = "Radial Ring"
    case telemetry = "System Monitor"
    case clipboard = "Clipboard Vault"
    case windowAudio = "Windows & Audio"
    case tidyCleaner = "Tidy & Cleaner"
    case settings = "Settings"

    var id: String { rawValue }
    var sfSymbol: String {
        switch self {
        case .overview: "square.grid.2x2.fill"
        case .ringStudio: "circle.hexagongrid.fill"
        case .telemetry: "gauge.with.dots.needle.67percent"
        case .clipboard: "doc.on.clipboard.fill"
        case .windowAudio: "macwindow.on.rectangle"
        case .tidyCleaner: "wand.and.stars"
        case .settings: "gearshape.fill"
        }
    }
}

struct ToastBanner: Equatable {
    let id = UUID()
    let title: String
    let detail: String
    let isError: Bool
    let outputURLs: [URL]
}

@MainActor
@Observable
final class AppState {
    // MARK: - Modular Toggles (Vorssaint Architecture)
    var enabledModules: Set<LoomModule> = Set(LoomModule.allCases) {
        didSet {
            savePreferences()
            reconcileServices()
        }
    }

    // MARK: - Appearance & Preferences
    var ringTheme: RingTheme = .liquidPrism { didSet { savePreferences() } }
    var hapticsEnabled: Bool = true { didSet { savePreferences() } }
    var doubleOptionEnabled: Bool = true { didSet { savePreferences() } }
    var hideDockIcon: Bool = false {
        didSet {
            savePreferences()
            NSApp.setActivationPolicy(hideDockIcon ? .accessory : .regular)
        }
    }
    var launchAtLogin: Bool = false {
        didSet {
            if #available(macOS 13.0, *) {
                do {
                    if launchAtLogin {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {}
            }
        }
    }

    // MARK: - Radial Command Ring State
    var isRingVisible: Bool = false
    var ringFiles: [URL] = []
    var isWindowSnapSubring: Bool = false
    var isProcessingAction: Bool = false
    var activeActionTitle: String = ""
    var compressionQuality: Double = 0.72
    var pendingPDFEncryptURL: URL? = nil
    var pdfPasswordInput: String = ""

    var ringCategory: FileCategory {
        FileCategory.categorize(urls: ringFiles)
    }

    var activeRingActions: [RingAction] {
        if isWindowSnapSubring {
            return RingCatalog.windowSnapActions
        }
        return RingCatalog.actions(for: ringCategory, fileCount: ringFiles.count)
    }

    // MARK: - Atoll Dynamic Notch Island State
    var isIslandExpanded: Bool = false
    var activeIslandTab: IslandTab = .media
    var shelfItems: [ShelfItem] = []
    var nowPlaying: NowPlayingState = .idle
    var isCameraMirrorActive: Bool = false

    // MARK: - Focus & Keep Awake State
    var isKeepAwakeActive: Bool = false
    var keepAwakePresetMinutes: Int? = nil
    var focusTotalSeconds: Int = 25 * 60
    var focusRemainingSeconds: Int = 25 * 60
    var isFocusRunning: Bool = false

    // MARK: - Telemetry & Sparkline History
    var snapshot: SystemSnapshot = .placeholder
    var cpuHistory: [Double] = Array(repeating: 0, count: 40)
    var memHistory: [Double] = Array(repeating: 0, count: 40)
    var netHistory: [Double] = Array(repeating: 0, count: 40)

    // MARK: - Clipboard Vault & Color Loupe
    var clipboardEntries: [ClipboardEntry] = []
    var colorSwatches: [ColorSwatch] = []

    // MARK: - Audio Mixer & Window Manager
    var outputDevices: [AudioDeviceInfo] = []
    var inputDevices: [AudioDeviceInfo] = []
    var masterVolume: Float = 0.5
    var isOutputMuted: Bool = false
    var isMicMuted: Bool = false
    var hasAccessibilityPermission: Bool = false

    // MARK: - Tidy & App Uninstaller
    var tidyFolderURL: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
    var tidyMoves: [TidyMove] = []
    var forgottenScreenshots: [URL] = []
    var appLeftoverReport: AppLeftoverReport? = nil

    // MARK: - Studio Navigation & Notifications
    var selectedSection: StudioSection = .overview
    var toast: ToastBanner? = nil
    var recentActivity: [String] = []

    // MARK: - Services
    let fileEngine = FileEngine()
    let tidyEngine = TidyAndCleanerEngine()
    let powerFocusService = PowerFocusService()
    let audioService = AudioMixerService()
    let mediaService = MediaControllerService()
    let windowService = WindowManagerService()
    let clipboardService = ClipboardService()
    let finderBridge = FinderBridgeService()
    let hotkeyService = HotkeyService()

    private let telemetryCollector = SystemTelemetryCollector()
    private var telemetryTimer: Timer?
    private var mediaTimer: Timer?
    private var focusTimer: Timer?
    private var toastDismissTask: Task<Void, Never>?

    var onRequestShowRing: (() -> Void)?
    var onRequestHideRing: (() -> Void)?
    var onRequestOpenStudio: ((StudioSection) -> Void)?
    var onRequestSyncIslandVisibility: ((Bool) -> Void)?

    init() {
        loadPreferences()
        refreshAudioAndPermissions()
        reconcileServices()
    }

    func isModuleEnabled(_ module: LoomModule) -> Bool {
        enabledModules.contains(module)
    }

    func toggleModule(_ module: LoomModule) {
        if enabledModules.contains(module) {
            enabledModules.remove(module)
        } else {
            enabledModules.insert(module)
        }
    }

    // MARK: - Service Lifecycle (Zero Waste When Modules Are Off)

    func reconcileServices() {
        // Telemetry timer
        if isModuleEnabled(.systemMonitor) || isModuleEnabled(.notchIsland) {
            if telemetryTimer == nil {
                sampleTelemetryNow()
                telemetryTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
                    Task { @MainActor in self?.sampleTelemetryNow() }
                }
            }
        } else {
            telemetryTimer?.invalidate()
            telemetryTimer = nil
        }

        // Media polling timer
        if isModuleEnabled(.notchIsland) || isModuleEnabled(.audioMixer) {
            if mediaTimer == nil {
                pollMediaNow()
                mediaTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
                    Task { @MainActor in self?.pollMediaNow() }
                }
            }
        } else {
            mediaTimer?.invalidate()
            mediaTimer = nil
        }

        // Clipboard watcher
        if isModuleEnabled(.clipboardVault) {
            clipboardService.start { [weak self] entry in
                self?.ingestClipboardEntry(entry)
            }
        } else {
            clipboardService.stop()
        }

        // Notch Island window visibility
        onRequestSyncIslandVisibility?(isModuleEnabled(.notchIsland))
    }

    func registerGlobalHotkeys() {
        hotkeyService.registerAll { [weak self] id in
            guard let self else { return }
            switch id {
            case .summonRing:
                guard self.isModuleEnabled(.radialRing) else { return }
                if self.isRingVisible {
                    self.dismissRing()
                } else {
                    self.summonRingAtCursor(inspectFinder: true)
                }
            case .toggleIsland:
                guard self.isModuleEnabled(.notchIsland) else { return }
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    self.isIslandExpanded.toggle()
                }
            case .snapLeft: self.performWindowSnap(.leftHalf)
            case .snapRight: self.performWindowSnap(.rightHalf)
            case .snapTop: self.performWindowSnap(.topHalf)
            case .snapBottom: self.performWindowSnap(.bottomHalf)
            case .snapMaximize: self.performWindowSnap(.maximize)
            case .snapCenter: self.performWindowSnap(.center)
            }
        }
    }

    // MARK: - Radial Ring Trigger & Actions

    func summonRingAtCursor(files: [URL]? = nil, inspectFinder: Bool = true) {
        isWindowSnapSubring = false
        pendingPDFEncryptURL = nil
        if let explicit = files {
            ringFiles = explicit
        } else if inspectFinder {
            let frontID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            if frontID == "com.apple.finder" {
                ringFiles = finderBridge.activeFinderSelection()
            } else {
                ringFiles = []
            }
        } else {
            ringFiles = []
        }
        isRingVisible = true
        performHaptic(.alignment)
        onRequestShowRing?()
    }

    func dismissRing() {
        isRingVisible = false
        isWindowSnapSubring = false
        pendingPDFEncryptURL = nil
        onRequestHideRing?()
    }

    func attachFilesToRing(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        ringFiles = urls
        isWindowSnapSubring = false
        performHaptic(.generic)
    }

    func executeRingAction(_ action: RingAction, anchorView: NSView? = nil) {
        performHaptic(.levelChange)

        switch action.kind {
        case .openWindowSnapRing:
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                isWindowSnapSubring = true
            }
            return

        case .snapLeftHalf: dismissRing(); performWindowSnap(.leftHalf); return
        case .snapRightHalf: dismissRing(); performWindowSnap(.rightHalf); return
        case .snapTopHalf: dismissRing(); performWindowSnap(.topHalf); return
        case .snapBottomHalf: dismissRing(); performWindowSnap(.bottomHalf); return
        case .snapTopLeft: dismissRing(); performWindowSnap(.topLeft); return
        case .snapTopRight: dismissRing(); performWindowSnap(.topRight); return
        case .snapCenter: dismissRing(); performWindowSnap(.center); return
        case .snapMaximize: dismissRing(); performWindowSnap(.maximize); return

        case .toggleKeepAwake:
            toggleKeepAwake()
            dismissRing()
            return

        case .toggleAppearance:
            powerFocusService.toggleSystemAppearance()
            showToast(title: "Toggled System Appearance", detail: "Switched macOS Light / Dark mode")
            dismissRing()
            return

        case .toggleFocusMode:
            toggleFocusTimer()
            if isModuleEnabled(.notchIsland) {
                activeIslandTab = .focus
                isIslandExpanded = true
            }
            dismissRing()
            return

        case .pickScreenColor:
            dismissRing()
            runColorLoupe()
            return

        case .screenOCR:
            dismissRing()
            Task {
                let res = await finderBridge.captureScreenRegionOCR()
                handleFileResult(res)
            }
            return

        case .toggleCameraMirror:
            dismissRing()
            isCameraMirrorActive.toggle()
            if isModuleEnabled(.notchIsland) {
                activeIslandTab = .focus
                isIslandExpanded = true
            }
            return

        case .openClipboardVault:
            dismissRing()
            onRequestOpenStudio?(.clipboard)
            return

        case .pinToShelf:
            addToShelf(ringFiles)
            if isModuleEnabled(.notchIsland) {
                activeIslandTab = .shelf
                isIslandExpanded = true
            }
            showToast(title: "Pinned \(ringFiles.count) to Loom Shelf", detail: "Drag out anytime from Dynamic Island")
            dismissRing()
            return

        case .copyPath:
            let joined = ringFiles.map(\.path).joined(separator: "\n")
            clipboardService.copyToPasteboard(joined)
            showToast(title: "Copied POSIX Path", detail: joined)
            dismissRing()
            return

        case .shareFiles:
            let urls = ringFiles
            finderBridge.presentShareSheet(for: urls, relativeTo: anchorView)
            return

        case .encryptPDF:
            if let first = ringFiles.first {
                pendingPDFEncryptURL = first
                pdfPasswordInput = ""
            }
            return

        case .inspectAppLeftovers:
            if let appURL = ringFiles.first {
                dismissRing()
                inspectAppForCleanup(appURL)
                onRequestOpenStudio?(.tidyCleaner)
            }
            return

        case .tidyFolder:
            if let folder = ringFiles.first {
                dismissRing()
                tidyFolderURL = folder
                previewTidyFolder()
                onRequestOpenStudio?(.tidyCleaner)
            }
            return

        default:
            break
        }

        // Async local file processing pipeline
        let files = ringFiles
        let quality = compressionQuality
        isProcessingAction = true
        activeActionTitle = action.title

        Task {
            let result = await runLocalFileAction(action.kind, files: files, quality: quality)
            isProcessingAction = false
            activeActionTitle = ""
            handleFileResult(result)
            if !result.isError {
                dismissRing()
            }
        }
    }

    func submitPDFEncryption() {
        guard let url = pendingPDFEncryptURL, !pdfPasswordInput.isEmpty else { return }
        let password = pdfPasswordInput
        pendingPDFEncryptURL = nil
        pdfPasswordInput = ""
        isProcessingAction = true
        activeActionTitle = "Locking PDF"
        Task {
            let res: FileOperationResult = await Task.detached(priority: .userInitiated) {
                let eng = FileEngine()
                do {
                    return try eng.encryptPDF(url, password: password)
                } catch {
                    return FileOperationResult(title: "Encryption Failed", detail: error.localizedDescription, isError: true)
                }
            }.value
            isProcessingAction = false
            handleFileResult(res)
            dismissRing()
        }
    }

    private func runLocalFileAction(_ kind: RingActionKind, files: [URL], quality: Double) async -> FileOperationResult {
        await Task.detached(priority: .userInitiated) {
            let eng = FileEngine()
            do {
                switch kind {
                case .convertToPNG:
                    return try eng.convertImages(files, to: .png, ext: "png")
                case .convertToJPG:
                    return try eng.convertImages(files, to: .jpeg, ext: "jpg", quality: 0.88)
                case .convertToWebP:
                    return try eng.convertImagesToWebP(files, quality: Int(quality * 100))
                case .compressImage:
                    return try eng.compressImages(files, quality: quality)
                case .removeBackground:
                    return try eng.removeBackground(files)
                case .stripEXIF:
                    return try eng.scrubEXIF(files)
                case .ocrImage:
                    return try eng.recognizeText(in: files)
                case .resizeHalf:
                    return try eng.resizeImages(files, scaleFactor: 0.5)
                case .imagesToPDF:
                    return try eng.imagesToPDF(files)
                case .compressPDF:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No PDF selected") }
                    return try eng.compressPDF(first)
                case .extractPDFText:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No PDF selected") }
                    return try eng.extractPDFText(first)
                case .mergePDFs:
                    return try eng.mergePDFs(files)
                case .splitPDF:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No PDF selected") }
                    return try eng.splitPDF(first)
                case .pdfToImages:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No PDF selected") }
                    return try eng.renderPDFToImages(first)
                case .compressVideo:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No video selected") }
                    return try await eng.compressVideo(first)
                case .extractAudio:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No video selected") }
                    return try await eng.extractAudio(from: first)
                case .videoToGIF:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No video selected") }
                    return try await eng.videoToGIF(first)
                case .stripAudio:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No video selected") }
                    return try await eng.stripAudio(from: first)
                case .trimPreviewClip:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No video selected") }
                    return try await eng.trimPreviewClip(first)
                case .audioToM4A:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No audio selected") }
                    return try await eng.convertAudio(first, targetExt: "m4a")
                case .audioToWAV:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No audio selected") }
                    return try await eng.convertAudio(first, targetExt: "wav")
                case .audioToMP3:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No audio selected") }
                    return try await eng.convertAudio(first, targetExt: "mp3")
                case .inspectMediaInfo:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No media selected") }
                    return try await eng.inspectMediaInfo(first)
                case .zipFiles:
                    return try eng.createZIP(from: files)
                case .copySHA256:
                    guard let first = files.first else { throw FileEngineError.invalidInput("No file selected") }
                    return try eng.computeSHA256(for: first)
                case .moveToTrash:
                    return try eng.moveToTrash(files)
                default:
                    return FileOperationResult(title: "Ready", detail: "Action completed.")
                }
            } catch {
                return FileOperationResult(title: "Action Failed", detail: error.localizedDescription, isError: true)
            }
        }.value
    }

    private func handleFileResult(_ result: FileOperationResult) {
        if let text = result.clipboardText {
            clipboardService.copyToPasteboard(text)
        }
        showToast(title: result.title, detail: result.detail, isError: result.isError, outputURLs: result.outputURLs)
        recordActivity("\(result.isError ? "⚠️" : "✦") \(result.title)")
    }

    // MARK: - Shelf Management (Atoll)

    func addToShelf(_ urls: [URL]) {
        for url in urls where !shelfItems.contains(where: { $0.url == url }) {
            shelfItems.insert(ShelfItem(url: url), at: 0)
        }
    }

    func removeFromShelf(_ item: ShelfItem) {
        shelfItems.removeAll { $0.id == item.id }
    }

    func clearShelf() {
        shelfItems.removeAll()
    }

    // MARK: - Keep Awake & Focus Timer

    func toggleKeepAwake(minutes: Int? = nil) {
        if let mins = minutes {
            isKeepAwakeActive = powerFocusService.enableKeepAwake(durationMinutes: mins)
            keepAwakePresetMinutes = mins
            showToast(title: "Keep Awake (\(mins)m)", detail: "Mac display & sleep inhibited locally via IOKit")
        } else {
            isKeepAwakeActive = powerFocusService.toggleKeepAwake(durationMinutes: nil)
            keepAwakePresetMinutes = nil
            showToast(
                title: isKeepAwakeActive ? "Keep Awake Enabled" : "Keep Awake Off",
                detail: isKeepAwakeActive ? "Your Mac will stay awake indefinitely" : "Normal sleep schedule restored"
            )
        }
        recordActivity(isKeepAwakeActive ? "☕ Keep Awake On" : "☾ Keep Awake Off")
    }

    func toggleFocusTimer() {
        if isFocusRunning {
            focusTimer?.invalidate()
            focusTimer = nil
            isFocusRunning = false
        } else {
            if focusRemainingSeconds <= 0 { focusRemainingSeconds = focusTotalSeconds }
            isFocusRunning = true
            focusTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if self.focusRemainingSeconds > 0 {
                        self.focusRemainingSeconds -= 1
                    } else {
                        self.focusTimer?.invalidate()
                        self.focusTimer = nil
                        self.isFocusRunning = false
                        self.performHaptic(.generic)
                        self.showToast(title: "Focus Sprint Complete", detail: "Great session — take a quick breather.")
                    }
                }
            }
        }
    }

    func resetFocusTimer(minutes: Int = 25) {
        focusTimer?.invalidate()
        focusTimer = nil
        isFocusRunning = false
        focusTotalSeconds = minutes * 60
        focusRemainingSeconds = focusTotalSeconds
    }

    var focusTimeFormatted: String {
        let m = focusRemainingSeconds / 60
        let s = focusRemainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    // MARK: - Window Snapping & Audio Mixer

    func performWindowSnap(_ preset: WindowSnapPreset) {
        guard isModuleEnabled(.windowManager) else { return }
        let res = windowService.snapFrontmostWindow(to: preset)
        hasAccessibilityPermission = windowService.hasAccessibilityPermission
        showToast(title: res.ok ? "Window Snapped" : "Accessibility Required", detail: res.message, isError: !res.ok)
    }

    func refreshAudioAndPermissions() {
        let devs = audioService.listDevices()
        outputDevices = devs.outputs
        inputDevices = devs.inputs
        masterVolume = audioService.outputVolume()
        isOutputMuted = audioService.isOutputMuted()
        isMicMuted = audioService.isMicMuted()
        hasAccessibilityPermission = windowService.hasAccessibilityPermission
    }

    func selectAudioDevice(_ dev: AudioDeviceInfo) {
        audioService.setDefaultDevice(dev.id, isOutput: dev.isOutput)
        refreshAudioAndPermissions()
        showToast(title: dev.isOutput ? "Output Switched" : "Input Switched", detail: dev.name)
    }

    func updateMasterVolume(_ val: Float) {
        masterVolume = val
        audioService.setOutputVolume(val)
    }

    func toggleOutputMute() {
        isOutputMuted.toggle()
        audioService.setOutputMuted(isOutputMuted)
    }

    func toggleMicMute() {
        isMicMuted.toggle()
        audioService.setMicMuted(isMicMuted)
        showToast(title: isMicMuted ? "Microphone Muted" : "Microphone Live", detail: "Updated CoreAudio input device")
    }

    // MARK: - Media Transport

    func pollMediaNow() {
        let svc = mediaService
        Task.detached(priority: .utility) {
            let state = svc.fetchNowPlaying()
            await MainActor.run { [weak self] in
                self?.nowPlaying = state
            }
        }
    }

    func mediaPlayPause() {
        let svc = mediaService
        let pref = nowPlaying.player
        Task.detached(priority: .userInitiated) {
            svc.playPause(preferred: pref)
            try? await Task.sleep(for: .milliseconds(250))
            let updated = svc.fetchNowPlaying()
            await MainActor.run { [weak self] in self?.nowPlaying = updated }
        }
    }

    func mediaNext() {
        let svc = mediaService
        let pref = nowPlaying.player
        Task.detached(priority: .userInitiated) {
            svc.nextTrack(preferred: pref)
            try? await Task.sleep(for: .milliseconds(300))
            let updated = svc.fetchNowPlaying()
            await MainActor.run { [weak self] in self?.nowPlaying = updated }
        }
    }

    func mediaPrevious() {
        let svc = mediaService
        let pref = nowPlaying.player
        Task.detached(priority: .userInitiated) {
            svc.previousTrack(preferred: pref)
            try? await Task.sleep(for: .milliseconds(300))
            let updated = svc.fetchNowPlaying()
            await MainActor.run { [weak self] in self?.nowPlaying = updated }
        }
    }

    // MARK: - Color Loupe & Clipboard

    func runColorLoupe() {
        finderBridge.pickScreenColor { [weak self] swatch in
            guard let self, let swatch else { return }
            self.colorSwatches.insert(swatch, at: 0)
            if self.colorSwatches.count > 16 { self.colorSwatches.removeLast() }
            self.clipboardService.copyToPasteboard(swatch.hex)
            self.showToast(title: "Color Picked \(swatch.hex)", detail: "\(swatch.rgb) copied to clipboard")
        }
    }

    private func ingestClipboardEntry(_ entry: ClipboardEntry) {
        clipboardEntries.removeAll { $0.content == entry.content && !$0.isPinned }
        clipboardEntries.insert(entry, at: 0)
        if clipboardEntries.count > 60 {
            if let lastUnpinned = clipboardEntries.lastIndex(where: { !$0.isPinned }) {
                clipboardEntries.remove(at: lastUnpinned)
            }
        }
    }

    func copyClipboardEntry(_ entry: ClipboardEntry) {
        clipboardService.copyToPasteboard(entry.content)
        showToast(title: "Copied to Clipboard", detail: entry.preview)
    }

    func togglePinClipboard(_ entry: ClipboardEntry) {
        if let idx = clipboardEntries.firstIndex(where: { $0.id == entry.id }) {
            clipboardEntries[idx].isPinned.toggle()
        }
    }

    func clearUnpinnedClipboard() {
        clipboardEntries.removeAll { !$0.isPinned }
        showToast(title: "Clipboard Cleared", detail: "Removed unpinned local history")
    }

    // MARK: - Tidy & App Cleaner

    func previewTidyFolder() {
        let folder = tidyFolderURL
        Task.detached(priority: .userInitiated) {
            let eng = TidyAndCleanerEngine()
            let moves = (try? eng.planTidy(folder: folder)) ?? []
            let shots = eng.findForgottenScreenshots(olderThanDays: 7)
            await MainActor.run { [weak self] in
                self?.tidyMoves = moves
                self?.forgottenScreenshots = shots
            }
        }
    }

    func executeTidyFolder() {
        let folder = tidyFolderURL
        let moves = tidyMoves
        guard !moves.isEmpty else { return }
        Task.detached(priority: .userInitiated) {
            let eng = TidyAndCleanerEngine()
            do {
                let count = try eng.applyTidy(folder: folder, moves: moves)
                await MainActor.run { [weak self] in
                    self?.tidyMoves = []
                    self?.showToast(title: "Organized \(count) Files", detail: "Undo available anytime via Undo Last Tidy")
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.showToast(title: "Tidy Failed", detail: error.localizedDescription, isError: true)
                }
            }
        }
    }

    func undoLastTidyFolder() {
        let folder = tidyFolderURL
        Task.detached(priority: .userInitiated) {
            let eng = TidyAndCleanerEngine()
            let restored = (try? eng.undoLastTidy(folder: folder)) ?? 0
            await MainActor.run { [weak self] in
                self?.showToast(
                    title: restored > 0 ? "Restored \(restored) Files" : "Nothing to Undo",
                    detail: restored > 0 ? "Returned files to original locations" : "No tidy manifest found in folder"
                )
                self?.previewTidyFolder()
            }
        }
    }

    func trashForgottenScreenshots() {
        let shots = forgottenScreenshots
        guard !shots.isEmpty else { return }
        do {
            let res = try fileEngine.moveToTrash(shots)
            forgottenScreenshots = []
            showToast(title: res.title, detail: res.detail)
        } catch {
            showToast(title: "Could Not Trash Screenshots", detail: error.localizedDescription, isError: true)
        }
    }

    func inspectAppForCleanup(_ appURL: URL) {
        Task.detached(priority: .userInitiated) {
            let eng = TidyAndCleanerEngine()
            let report = eng.scanAppLeftovers(appURL: appURL)
            await MainActor.run { [weak self] in
                self?.appLeftoverReport = report
            }
        }
    }

    func trashSelectedAppLeftovers() {
        guard let report = appLeftoverReport else { return }
        let targets = report.items.filter(\.selected).map(\.url)
        guard !targets.isEmpty else { return }
        do {
            let res = try fileEngine.moveToTrash(targets)
            showToast(title: res.title, detail: "Safely moved selected leftovers for \(report.appName) to Trash")
            appLeftoverReport = nil
        } catch {
            showToast(title: "Cleanup Error", detail: error.localizedDescription, isError: true)
        }
    }

    // MARK: - Telemetry Sampling

    private func sampleTelemetryNow() {
        let s = telemetryCollector.sample()
        snapshot = s
        cpuHistory.append(s.cpuPercent)
        if cpuHistory.count > 40 { cpuHistory.removeFirst() }
        memHistory.append(s.memoryPercent)
        if memHistory.count > 40 { memHistory.removeFirst() }
        netHistory.append(min(100, s.networkDownKBps / 50.0))
        if netHistory.count > 40 { netHistory.removeFirst() }
    }

    // MARK: - Toast, Haptics & Persistence

    func showToast(title: String, detail: String, isError: Bool = false, outputURLs: [URL] = []) {
        toastDismissTask?.cancel()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
            toast = ToastBanner(title: title, detail: detail, isError: isError, outputURLs: outputURLs)
        }
        toastDismissTask = Task {
            try? await Task.sleep(for: .seconds(4.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self.toast = nil
            }
        }
    }

    func performHaptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        guard hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    private func recordActivity(_ line: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
        recentActivity.insert("[\(stamp)] \(line)", at: 0)
        if recentActivity.count > 25 { recentActivity.removeLast() }
    }

    private func savePreferences() {
        let ud = UserDefaults.standard
        ud.set(enabledModules.map(\.rawValue), forKey: "loombx.enabledModules")
        ud.set(ringTheme.rawValue, forKey: "loombx.ringTheme")
        ud.set(hapticsEnabled, forKey: "loombx.haptics")
        ud.set(doubleOptionEnabled, forKey: "loombx.doubleOption")
        ud.set(hideDockIcon, forKey: "loombx.hideDock")
    }

    private func loadPreferences() {
        let ud = UserDefaults.standard
        if let rawMods = ud.stringArray(forKey: "loombx.enabledModules") {
            let decoded = Set(rawMods.compactMap(LoomModule.init(rawValue:)))
            if !decoded.isEmpty { enabledModules = decoded }
        }
        if let rawTheme = ud.string(forKey: "loombx.ringTheme"), let t = RingTheme(rawValue: rawTheme) {
            ringTheme = t
        }
        if ud.object(forKey: "loombx.haptics") != nil {
            hapticsEnabled = ud.bool(forKey: "loombx.haptics")
        }
        if ud.object(forKey: "loombx.doubleOption") != nil {
            doubleOptionEnabled = ud.bool(forKey: "loombx.doubleOption")
        }
        hideDockIcon = ud.bool(forKey: "loombx.hideDock")
    }
}
