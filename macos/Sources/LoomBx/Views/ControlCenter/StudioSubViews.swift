import AppKit
import LoomBxCore
import SwiftUI

// MARK: - Radial Ring Studio Section

struct RingStudioSectionView: View {
    @Bindable var state: AppState
    @State private var previewCategory: FileCategory = .image

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Radial Ring Studio")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            // Theme Picker
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Glass Material & Aura Theme")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    HStack(spacing: 10) {
                        ForEach(RingTheme.allCases) { theme in
                            let selected = state.ringTheme == theme
                            let accents = LoomDesign.themeAccent(for: theme)
                            Button {
                                withAnimation(LoomDesign.snappySpring) {
                                    state.ringTheme = theme
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 4) {
                                        ForEach(0..<4, id: \.self) { i in
                                            Circle().fill(accents[i]).frame(width: 9, height: 9)
                                        }
                                    }
                                    Text(theme.rawValue)
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                    Text(theme.description)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.6))
                                        .lineLimit(2)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(selected ? Color.white.opacity(0.14) : Color.white.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(selected ? accents[0] : Color.white.opacity(0.1), lineWidth: selected ? 1.8 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Context Ring Catalog Preview
            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Context-Aware Ring Actions")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Button("Open Live Ring Now") {
                            state.summonRingAtCursor(inspectFinder: false)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .tint(Color(hex: "#22D3EE"))
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach([FileCategory.image, .pdf, .video, .audio, .folder, .appBundle, .system], id: \.self) { cat in
                                Button {
                                    previewCategory = cat
                                } label: {
                                    Label(cat.displayName, systemImage: cat.sfSymbol)
                                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(previewCategory == cat ? .black : .white.opacity(0.8))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(previewCategory == cat ? Color(hex: "#22D3EE") : Color.white.opacity(0.09)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    let actions = RingCatalog.actions(for: previewCategory, fileCount: 2)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        ForEach(actions) { action in
                            HStack(spacing: 10) {
                                Image(systemName: action.sfSymbol)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color(hex: action.accentHex))
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(action.title)
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                    Text(action.subtitle)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                Spacer()
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.06)))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - System Telemetry Section

struct TelemetrySectionView: View {
    @Bindable var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Real-Time Hardware Telemetry")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(state.snapshot.chipName) • Up \(state.snapshot.uptimeFormatted)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                chartCard(
                    title: "CPU Utilization",
                    metric: String(format: "%.1f%%", state.snapshot.cpuPercent),
                    detail: "Native Mach host_statistics sampling",
                    tint: Color(hex: "#22D3EE"),
                    values: state.cpuHistory
                )
                chartCard(
                    title: "Memory Pressure",
                    metric: String(format: "%.2f / %.0f GB", state.snapshot.memoryUsedGB, state.snapshot.memoryTotalGB),
                    detail: String(format: "%.0f%% active + wired + compressed", state.snapshot.memoryPercent),
                    tint: Color(hex: "#A855F7"),
                    values: state.memHistory
                )
                chartCard(
                    title: "Network Throughput",
                    metric: String(format: "↓ %.0f KB/s  ↑ %.0f KB/s", state.snapshot.networkDownKBps, state.snapshot.networkUpKBps),
                    detail: "Aggregated non-loopback interfaces",
                    tint: Color(hex: "#38BDF8"),
                    values: state.netHistory
                )
                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Power, Storage & Thermals")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        statRow("Battery", value: state.snapshot.batteryPercent.map { "\($0)% \(state.snapshot.isCharging ? "(Charging)" : state.snapshot.isPluggedIn ? "(Plugged In)" : "(Battery)")" } ?? "Desktop AC Power")
                        statRow("Thermal State", value: state.snapshot.thermalLabel)
                        statRow("Storage Available", value: String(format: "%.1f GB free of %.0f GB", state.snapshot.diskFreeGB, state.snapshot.diskTotalGB))
                        statRow("Keep Awake", value: state.isKeepAwakeActive ? "Active (IOPMAssertion)" : "Inactive")
                    }
                }
            }
        }
    }

    private func chartCard(title: String, metric: String, detail: String, tint: Color, values: [Double]) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    Text(metric)
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(tint)
                }
                SparklineView(values: values, tint: tint)
                    .frame(height: 82)
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    private func statRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
            Spacer()
            Text(value).font(.system(size: 12.5, weight: .semibold, design: .rounded)).foregroundStyle(.white)
        }
    }
}

// MARK: - Clipboard Vault & Color Loupe Section

struct ClipboardVaultSectionView: View {
    @Bindable var state: AppState
    @State private var searchText = ""

    private var filtered: [ClipboardEntry] {
        let sorted = state.clipboardEntries.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.timestamp > rhs.timestamp
        }
        guard !searchText.isEmpty else { return sorted }
        return sorted.filter { $0.content.localizedCaseInsensitiveContains(searchText) || $0.sourceApp.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Local Clipboard Vault")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    state.runColorLoupe()
                } label: {
                    Label("Pick Screen Color", systemImage: "eyedropper.halffull")
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "#6366F1"))

                Button("Clear Unpinned") {
                    state.clearUnpinnedClipboard()
                }
                .buttonStyle(.bordered)
            }

            if !state.colorSwatches.isEmpty {
                GlassCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recent Color Loupe Swatches")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.75))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(state.colorSwatches) { sw in
                                    Button {
                                        state.clipboardService.copyToPasteboard(sw.hex)
                                        state.showToast(title: "Copied \(sw.hex)", detail: sw.swiftCode)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(Color(hex: sw.hex))
                                                .frame(width: 16, height: 16)
                                                .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                                            Text(sw.hex)
                                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.white)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(Color.white.opacity(0.08)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }

            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.5))
                TextField("Search local clipboard history…", text: $searchText)
                    .textFieldStyle(.plain)
                    .foregroundStyle(.white)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.08)))

            if filtered.isEmpty {
                GlassCard {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 28))
                            .foregroundStyle(.white.opacity(0.4))
                        Text("Copy anything on your Mac to capture it locally")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(filtered) { entry in
                        GlassCard(padding: 12, cornerRadius: 14) {
                            HStack(spacing: 12) {
                                if let hex = entry.hexColor {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 22, height: 22)
                                        .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
                                } else {
                                    Image(systemName: entry.kind == .url ? "link" : entry.kind == .code ? "chevron.left.forwardslash.chevron.right" : "text.alignleft")
                                        .font(.system(size: 14))
                                        .foregroundStyle(Color(hex: "#22D3EE"))
                                        .frame(width: 22)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.preview)
                                        .font(.system(size: 12.5, weight: .medium, design: entry.kind == .code ? .monospaced : .default))
                                        .foregroundStyle(.white)
                                        .lineLimit(2)
                                    Text("\(entry.sourceApp) • \(entry.timestamp.formatted(date: .omitted, time: .shortened))")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.48))
                                }
                                Spacer()
                                Button {
                                    state.togglePinClipboard(entry)
                                } label: {
                                    Image(systemName: entry.isPinned ? "pin.fill" : "pin")
                                        .foregroundStyle(entry.isPinned ? Color(hex: "#F59E0B") : .white.opacity(0.45))
                                }
                                .buttonStyle(.plain)

                                Button("Copy") {
                                    state.copyClipboardEntry(entry)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Windows & Audio Section (Vorssaint Power Utilities)

struct WindowAudioSectionView: View {
    @Bindable var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Window Snap Studio & CoreAudio Hub")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            // Window Snapper
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Window Layout Snapper")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Global shortcuts: ⌃⌥ ← / → / ↑ / ↓ / ↩ / C")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        if state.hasAccessibilityPermission {
                            Label("Accessibility Ready", systemImage: "checkmark.shield.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Color(hex: "#10B981"))
                        } else {
                            Button("Grant Accessibility") {
                                state.windowService.requestAccessibilityPermission()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .tint(Color(hex: "#F97316"))
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 10)], spacing: 10) {
                        ForEach(WindowSnapPreset.allCases) { preset in
                            Button {
                                state.performWindowSnap(preset)
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: preset.sfSymbol)
                                        .foregroundStyle(Color(hex: "#F97316"))
                                    Text(preset.rawValue)
                                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.08)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // CoreAudio Mixer & Routing
            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("CoreAudio Device & Volume Mixer")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Button {
                            state.refreshAudioAndPermissions()
                        } label: {
                            Label("Refresh", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    HStack(spacing: 14) {
                        Button {
                            state.toggleOutputMute()
                        } label: {
                            Image(systemName: state.isOutputMuted ? "speaker.slash.fill" : "speaker.wave.3.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(state.isOutputMuted ? Color(hex: "#EF4444") : Color(hex: "#22D3EE"))
                        }
                        .buttonStyle(.plain)

                        Slider(value: Binding(
                            get: { Double(state.masterVolume) },
                            set: { state.updateMasterVolume(Float($0)) }
                        ), in: 0...1)
                        .tint(Color(hex: "#22D3EE"))

                        Text("\(Int(state.masterVolume * 100))%")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .frame(width: 40)

                        Button {
                            state.toggleMicMute()
                        } label: {
                            Label(state.isMicMuted ? "Mic Muted" : "Mic Live", systemImage: state.isMicMuted ? "mic.slash.fill" : "mic.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .tint(state.isMicMuted ? Color(hex: "#EF4444") : Color(hex: "#10B981"))
                    }

                    HStack(alignment: .top, spacing: 14) {
                        audioDeviceColumn(title: "Output Devices", devices: state.outputDevices)
                        audioDeviceColumn(title: "Input Devices", devices: state.inputDevices)
                    }
                }
            }
        }
        .onAppear { state.refreshAudioAndPermissions() }
    }

    private func audioDeviceColumn(title: String, devices: [AudioDeviceInfo]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.white.opacity(0.6))
            ForEach(devices) { dev in
                Button {
                    state.selectAudioDevice(dev)
                } label: {
                    HStack {
                        Image(systemName: dev.isDefault ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(dev.isDefault ? Color(hex: "#22D3EE") : .white.opacity(0.35))
                        Text(dev.name)
                            .font(.system(size: 12, weight: dev.isDefault ? .bold : .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int(dev.sampleRate / 1000))kHz")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(dev.isDefault ? Color(hex: "#22D3EE").opacity(0.16) : Color.white.opacity(0.05)))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Folder Tidy, Screenshot Cleaner & App Leftover Uninstaller

struct TidyCleanerSectionView: View {
    @Bindable var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Folder Tidy & Safe App Cleaner")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            // Folder Tidy Card
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Smart Folder Organizer (Undoable)")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Target: \(state.tidyFolderURL.path)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        Button("Choose Folder…") {
                            let panel = NSOpenPanel()
                            panel.canChooseDirectories = true
                            panel.canChooseFiles = false
                            if panel.runModal() == .OK, let u = panel.url {
                                state.tidyFolderURL = u
                                state.previewTidyFolder()
                            }
                        }
                        .buttonStyle(.bordered)

                        Button("Scan Preview") {
                            state.previewTidyFolder()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(hex: "#22D3EE"))
                    }

                    if !state.tidyMoves.isEmpty {
                        Text("\(state.tidyMoves.count) loose files ready to sort into clean buckets:")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: "#22D3EE"))

                        ScrollView {
                            VStack(alignment: .leading, spacing: 5) {
                                ForEach(state.tidyMoves.prefix(20)) { move in
                                    HStack {
                                        Text(URL(fileURLWithPath: move.sourcePath).lastPathComponent)
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.white.opacity(0.85))
                                            .lineLimit(1)
                                        Spacer()
                                        Text("→ \(move.folderBucket)/")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundStyle(Color(hex: "#A855F7"))
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 140)
                    }

                    HStack(spacing: 10) {
                        Button("Organize Now") {
                            state.executeTidyFolder()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(hex: "#10B981"))
                        .disabled(state.tidyMoves.isEmpty)

                        Button("Undo Last Tidy") {
                            state.undoLastTidyFolder()
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        if !state.forgottenScreenshots.isEmpty {
                            Button("Trash \(state.forgottenScreenshots.count) Old Screenshots (>7d)") {
                                state.trashForgottenScreenshots()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(hex: "#F97316"))
                        }
                    }
                }
            }

            // Safe App Uninstaller Leftover Scanner
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Safe App Leftover Inspector")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Scans ~/Library caches, preferences & containers. Moves chosen items safely to Trash (never rm -rf).")
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        Button("Inspect .app Bundle…") {
                            let panel = NSOpenPanel()
                            panel.directoryURL = URL(fileURLWithPath: "/Applications")
                            panel.canChooseFiles = true
                            panel.canChooseDirectories = false
                            if panel.runModal() == .OK, let u = panel.url {
                                state.inspectAppForCleanup(u)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(hex: "#EC4899"))
                    }

                    if let report = state.appLeftoverReport {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("\(report.appName) (\(report.bundleIdentifier))")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text("Total: \(ByteCountFormatter.string(fromByteCount: report.totalBytes, countStyle: .file))")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Color(hex: "#EC4899"))
                            }

                            ForEach(report.items.indices, id: \.self) { idx in
                                let item = report.items[idx]
                                HStack {
                                    Toggle("", isOn: Binding(
                                        get: { state.appLeftoverReport?.items[idx].selected ?? false },
                                        set: { state.appLeftoverReport?.items[idx].selected = $0 }
                                    ))
                                    .labelsHidden()
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(item.kind): \(item.url.lastPathComponent)")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text(item.url.path)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.5))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(item.formattedSize)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                            }

                            HStack {
                                Spacer()
                                Button("Move Selected to Trash") {
                                    state.trashSelectedAppLeftovers()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color(hex: "#EF4444"))
                            }
                        }
                    }
                }
            }
        }
        .onAppear { state.previewTidyFolder() }
    }
}

// MARK: - Settings Section

struct SettingsSectionView: View {
    @Bindable var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Preferences & Privacy")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    Toggle("Enable Tactile Haptic Feedback on Ring Hover", isOn: $state.hapticsEnabled)
                    Toggle("Double-Tap Option (⌥⌥) to Summon Loom Ring", isOn: $state.doubleOptionEnabled)
                    Toggle("Hide Dock Icon (Menu Bar + Notch Only)", isOn: $state.hideDockIcon)
                    Toggle("Launch LoomBx Automatically at Login", isOn: $state.launchAtLogin)
                }
                .foregroundStyle(.white)
            }

            GlassCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Global Keyboard Shortcuts")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    shortcutRow("Summon Loom Radial Ring", keys: "⌥ Space  or  ⌥⌥")
                    shortcutRow("Toggle Dynamic Notch Island", keys: "⌥⇧ I")
                    shortcutRow("Snap Window Left / Right", keys: "⌃⌥ ← / →")
                    shortcutRow("Snap Window Top / Bottom", keys: "⌃⌥ ↑ / ↓")
                    shortcutRow("Maximize / Studio Center", keys: "⌃⌥ ↩ / C")
                }
            }

            GlassCard {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Verified Local-Only Security Guarantee", systemImage: "lock.shield.fill")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: "#10B981"))
                    Text("LoomBx executes all image processing, Vision neural cutouts, OCR, PDF encryption, audio routing, clipboard storage, and hardware telemetry 100% locally on your Mac. Zero analytics, zero auto-update phone-homes, zero cloud servers.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }
        }
    }

    private func shortcutRow(_ title: String, keys: String) -> some View {
        HStack {
            Text(title).font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.8))
            Spacer()
            Text(keys)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(hex: "#22D3EE"))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.08)))
        }
    }
}
