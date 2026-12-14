import AppKit
import LoomBxCore
import SwiftUI
import UniformTypeIdentifiers

/// Interactive Dynamic Island / Notch Live Hub for LoomBx (Atoll capabilities fused with Loom Ring).
struct NotchIslandView: View {
    @Bindable var state: AppState
    @State private var isDropHovering = false
    @State private var hoverCollapseTask: Task<Void, Never>?
    @State private var eqPhase: Double = 0

    private let hasPhysicalNotch: Bool = (NSScreen.main?.safeAreaInsets.top ?? 0) > 0

    var body: some View {
        VStack(spacing: 8) {
            // Main Dynamic Island Capsule
            islandBody
                .onHover { hovering in
                    hoverCollapseTask?.cancel()
                    if hovering {
                        withAnimation(LoomDesign.fluidSpring) {
                            state.isIslandExpanded = true
                        }
                    } else if !isDropHovering && !state.isCameraMirrorActive {
                        hoverCollapseTask = Task {
                            try? await Task.sleep(for: .milliseconds(420))
                            guard !Task.isCancelled else { return }
                            await MainActor.run {
                                withAnimation(LoomDesign.fluidSpring) {
                                    state.isIslandExpanded = false
                                }
                            }
                        }
                    }
                }
                .onDrop(of: [.fileURL], isTargeted: $isDropHovering) { providers in
                    handleShelfDrop(providers)
                }
                .onChange(of: isDropHovering) { _, targeted in
                    if targeted {
                        withAnimation(LoomDesign.fluidSpring) {
                            state.activeIslandTab = .shelf
                            state.isIslandExpanded = true
                        }
                    }
                }

            // Live Action Toast Pill right beneath the Notch Island
            if let toast = state.toast {
                toastPill(toast)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            Spacer(minLength: 0)
        }
        .frame(width: 560, height: 290, alignment: .top)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                eqPhase = 1
            }
        }
    }

    private var islandBody: some View {
        let expanded = state.isIslandExpanded
        let targetWidth: CGFloat = expanded ? 516 : 228
        let targetHeight: CGFloat = expanded ? 196 : 34

        return ZStack(alignment: .top) {
            // Obsidian Liquid Glass Hardware-Hugging Shape
            UnevenRoundedRectangle(
                topLeadingRadius: hasPhysicalNotch ? 6 : 18,
                bottomLeadingRadius: expanded ? 28 : 17,
                bottomTrailingRadius: expanded ? 28 : 17,
                topTrailingRadius: hasPhysicalNotch ? 6 : 18,
                style: .continuous
            )
            .fill(Color.black.opacity(0.95))
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: hasPhysicalNotch ? 6 : 18,
                    bottomLeadingRadius: expanded ? 28 : 17,
                    bottomTrailingRadius: expanded ? 28 : 17,
                    topTrailingRadius: hasPhysicalNotch ? 6 : 18,
                    style: .continuous
                )
                .strokeBorder(
                    LinearGradient(
                        colors: isDropHovering
                            ? [Color(hex: "#22D3EE"), Color(hex: "#A855F7")]
                            : [Color.white.opacity(expanded ? 0.24 : 0.14), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: isDropHovering ? 2 : 1
                )
            )
            .shadow(color: .black.opacity(expanded ? 0.55 : 0.35), radius: expanded ? 24 : 10, x: 0, y: expanded ? 10 : 4)

            if expanded {
                expandedContent
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            } else {
                compactPillContent
                    .transition(.opacity)
            }
        }
        .frame(width: targetWidth, height: targetHeight)
        .padding(.top, hasPhysicalNotch ? 0 : 6)
        .animation(LoomDesign.fluidSpring, value: expanded)
    }

    // MARK: - Compact Notch Pill

    private var compactPillContent: some View {
        HStack(spacing: 10) {
            // Left Ambient Badge
            HStack(spacing: 6) {
                Circle()
                    .fill(LoomDesign.prismGradient)
                    .frame(width: 9, height: 9)
                    .shadow(color: Color(hex: "#22D3EE").opacity(0.8), radius: 4)

                if state.isFocusRunning {
                    Text(state.focusTimeFormatted)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(hex: "#F59E0B"))
                } else if state.nowPlaying.isPlaying {
                    Text(state.nowPlaying.title)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                        .frame(maxWidth: 74, alignment: .leading)
                } else {
                    Text("LoomBx")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.86))
                }
            }

            Spacer(minLength: 4)

            // Right Live Telemetry / Music Equalizer / Shelf Counter
            HStack(spacing: 7) {
                if state.isKeepAwakeActive {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(hex: "#F59E0B"))
                }
                if !state.shelfItems.isEmpty {
                    HStack(spacing: 2) {
                        Image(systemName: "tray.fill")
                            .font(.system(size: 9))
                        Text("\(state.shelfItems.count)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(Color(hex: "#22D3EE"))
                }
                if state.nowPlaying.isPlaying {
                    MiniEqualizerBars(phase: eqPhase)
                } else {
                    Text(String(format: "%.0f%%", state.snapshot.cpuPercent))
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(LoomDesign.fluidSpring) {
                state.isIslandExpanded = true
            }
        }
    }

    // MARK: - Expanded Dynamic Island Hub

    private var expandedContent: some View {
        VStack(spacing: 10) {
            // Top Tab Strip + Quick Actions
            HStack(spacing: 6) {
                ForEach(IslandTab.allCases) { tab in
                    let active = state.activeIslandTab == tab
                    Button {
                        withAnimation(LoomDesign.snappySpring) {
                            state.activeIslandTab = tab
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.sfSymbol)
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                            if tab == .shelf && !state.shelfItems.isEmpty {
                                Text("\(state.shelfItems.count)")
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(Color(hex: "#22D3EE").opacity(0.28)))
                            }
                        }
                        .foregroundStyle(active ? .white : .white.opacity(0.55))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(active ? Color.white.opacity(0.15) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                // Quick Summon Radial Ring right from the Notch
                Button {
                    state.summonRingAtCursor(inspectFinder: true)
                } label: {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#22D3EE"))
                        .padding(6)
                        .background(Circle().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
                .help("Summon Loom Radial Ring (⌥ Space)")

                Button {
                    state.onRequestOpenStudio?(.overview)
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(6)
                        .background(Circle().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
                .help("Open LoomBx Studio Control Center")
            }
            .padding(.top, 12)
            .padding(.horizontal, 16)

            // Tab Body
            Group {
                switch state.activeIslandTab {
                case .media: mediaDeckTab
                case .shelf: shelfTrayTab
                case .stats: statsHudTab
                case .focus: focusAndMirrorTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
    }

    // MARK: Tab 1 — Media Deck
    private var mediaDeckTab: some View {
        HStack(spacing: 14) {
            // Luminous Prism Album Tile
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LoomDesign.prismGradient)
                    .frame(width: 68, height: 68)
                    .opacity(state.nowPlaying.player == .none ? 0.35 : 0.92)
                Image(systemName: state.nowPlaying.isPlaying ? "waveform" : "music.note")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(state.nowPlaying.player.rawValue.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#22D3EE"))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color(hex: "#22D3EE").opacity(0.16)))
                    if state.nowPlaying.isPlaying {
                        MiniEqualizerBars(phase: eqPhase)
                    }
                }
                Text(state.nowPlaying.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(state.nowPlaying.artist)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)

                // Track progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.14)).frame(height: 4)
                        Capsule()
                            .fill(LoomDesign.prismGradient)
                            .frame(width: geo.size.width * state.nowPlaying.progress, height: 4)
                    }
                }
                .frame(height: 4)
                .padding(.top, 2)
            }

            Spacer(minLength: 4)

            // Transport Controls
            HStack(spacing: 10) {
                Button { state.mediaPrevious() } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)

                Button { state.mediaPlayPause() } label: {
                    Image(systemName: state.nowPlaying.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button { state.mediaNext() } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Tab 2 — Loom Drop Shelf (Drag files into Notch -> Process in Radial Ring!)
    private var shelfTrayTab: some View {
        VStack(spacing: 8) {
            if state.shelfItems.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Color(hex: "#22D3EE"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Drop Files Here into Loom Shelf")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Hold files temporarily in your notch, drag out, or send straight to Loom Ring.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    Spacer()
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        .foregroundStyle(isDropHovering ? Color(hex: "#22D3EE") : Color.white.opacity(0.22))
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(state.shelfItems) { item in
                            HStack(spacing: 8) {
                                Image(systemName: item.category.sfSymbol)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color(hex: "#22D3EE"))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                        .frame(maxWidth: 105, alignment: .leading)
                                    Text(item.formattedSize)
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                                Button {
                                    state.removeFromShelf(item)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.white.opacity(0.45))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.1)))
                            .onDrag {
                                NSItemProvider(object: item.url as NSURL)
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        let urls = state.shelfItems.map(\.url)
                        state.summonRingAtCursor(files: urls, inspectFinder: false)
                    } label: {
                        Label("Process in Loom Ring", systemImage: "circle.hexagongrid.fill")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(Color(hex: "#6366F1"))

                    Button("Reveal") {
                        state.finderBridge.revealInFinder(state.shelfItems.map(\.url))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()

                    Button("Clear") { state.clearShelf() }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }

    // MARK: Tab 3 — Live Hardware HUD
    private var statsHudTab: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                hudMetricTile(title: "CPU", value: String(format: "%.0f%%", state.snapshot.cpuPercent), tint: Color(hex: "#22D3EE"), icon: "cpu")
                hudMetricTile(title: "MEMORY", value: String(format: "%.1f GB", state.snapshot.memoryUsedGB), tint: Color(hex: "#A855F7"), icon: "memorychip")
                hudMetricTile(
                    title: "BATTERY",
                    value: state.snapshot.batteryPercent.map { "\($0)%" } ?? "AC",
                    tint: state.snapshot.isCharging ? Color(hex: "#10B981") : Color(hex: "#F59E0B"),
                    icon: state.snapshot.isCharging ? "battery.100.bolt" : "battery.75"
                )
                hudMetricTile(title: "DOWN", value: formatSpeed(state.snapshot.networkDownKBps), tint: Color(hex: "#38BDF8"), icon: "arrow.down.circle")
            }

            HStack(spacing: 8) {
                quickChip(title: state.isKeepAwakeActive ? "Awake ON" : "Keep Awake", icon: "cup.and.saucer.fill", active: state.isKeepAwakeActive) {
                    state.toggleKeepAwake()
                }
                quickChip(title: "Color Loupe", icon: "eyedropper.halffull", active: false) {
                    state.runColorLoupe()
                }
                quickChip(title: "Screen OCR", icon: "text.viewfinder", active: false) {
                    Task {
                        let res = await state.finderBridge.captureScreenRegionOCR()
                        if let text = res.clipboardText { state.clipboardService.copyToPasteboard(text) }
                        state.showToast(title: res.title, detail: res.detail, isError: res.isError)
                    }
                }
                quickChip(title: state.isMicMuted ? "Mic Muted" : "Mic Live", icon: state.isMicMuted ? "mic.slash.fill" : "mic.fill", active: state.isMicMuted) {
                    state.toggleMicMute()
                }
            }
        }
    }

    // MARK: Tab 4 — Focus Timer & Quick Camera Mirror
    private var focusAndMirrorTab: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("FOCUS SPRINT")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#F59E0B"))
                Text(state.focusTimeFormatted)
                    .font(.system(size: 32, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                HStack(spacing: 6) {
                    Button(state.isFocusRunning ? "Pause" : "Start") {
                        state.toggleFocusTimer()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(Color(hex: "#F59E0B"))

                    Button("25m") { state.resetFocusTimer(minutes: 25) }
                        .buttonStyle(.bordered).controlSize(.small)
                    Button("45m") { state.resetFocusTimer(minutes: 45) }
                        .buttonStyle(.bordered).controlSize(.small)
                }
            }

            Spacer()

            // Quick Local Camera Mirror (Atoll + Vorssaint signature feature!)
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 148, height: 84)
                    if state.isCameraMirrorActive {
                        CameraMirrorView(isActive: true)
                            .frame(width: 148, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else {
                        VStack(spacing: 4) {
                            Image(systemName: "video.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(.white.opacity(0.55))
                            Text("Mirror Off")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                    }
                }
                Button(state.isCameraMirrorActive ? "Close Mirror" : "Open Mirror") {
                    withAnimation(LoomDesign.snappySpring) {
                        state.isCameraMirrorActive.toggle()
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
    }

    private func hudMetricTile(title: String, value: String, tint: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.08)))
    }

    private func quickChip(title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 10.5))
                Text(title).font(.system(size: 10.5, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(active ? .black : .white.opacity(0.9))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(active ? Color(hex: "#F59E0B") : Color.white.opacity(0.11))
            )
        }
        .buttonStyle(.plain)
    }

    private func toastPill(_ toast: ToastBanner) -> some View {
        HStack(spacing: 10) {
            Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(toast.isError ? Color(hex: "#F97316") : Color(hex: "#10B981"))
            VStack(alignment: .leading, spacing: 1) {
                Text(toast.title)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(toast.detail)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }
            if !toast.outputURLs.isEmpty {
                Button("Reveal") {
                    state.finderBridge.revealInFinder(toast.outputURLs)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
                .tint(Color(hex: "#22D3EE"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.88))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
        )
        .shadow(color: .black.opacity(0.38), radius: 12, x: 0, y: 6)
    }

    private func formatSpeed(_ kbps: Double) -> String {
        if kbps >= 1024 { return String(format: "%.1f MB/s", kbps / 1024.0) }
        return String(format: "%.0f KB/s", kbps)
    }

    private func handleShelfDrop(_ providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var resolved: URL?
                if let data = item as? Data {
                    resolved = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolved = url
                }
                if let url = resolved {
                    Task { @MainActor in
                        state.addToShelf([url])
                    }
                }
            }
        }
        return accepted
    }
}

private struct MiniEqualizerBars: View {
    let phase: Double
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<4, id: \.self) { i in
                let h = 4.0 + (i.isMultiple(of: 2) ? (phase * 8.0) : ((1.0 - phase) * 8.0))
                Capsule()
                    .fill(LoomDesign.prismGradient)
                    .frame(width: 2.5, height: max(4, h))
            }
        }
        .frame(height: 13)
    }
}
