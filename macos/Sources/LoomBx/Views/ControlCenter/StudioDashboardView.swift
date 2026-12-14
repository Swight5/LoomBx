import AppKit
import LoomBxCore
import SwiftUI
import UniformTypeIdentifiers

/// Main Vorssaint-style Modular Control Center window for LoomBx.
struct StudioDashboardView: View {
    @Bindable var state: AppState

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()

            // Subtle ambient obsidian prism atmospheric glow
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.08, blue: 0.14).opacity(0.86),
                    Color(red: 0.04, green: 0.05, blue: 0.09).opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            HStack(spacing: 0) {
                sidebar
                Divider().overlay(Color.white.opacity(0.08))
                detailContent
            }
        }
        .frame(minWidth: 940, minHeight: 620)
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Brand Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(LoomDesign.prismGradient)
                        .frame(width: 34, height: 34)
                    Image(systemName: "cube.transparent.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("LoomBx")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Local Mac Suite")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 18)

            // Primary CTA: Summon Radial Ring
            Button {
                state.summonRingAtCursor(inspectFinder: true)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Summon Ring")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    Spacer()
                    Text("⌥ Space")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.black.opacity(0.28)))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LoomDesign.prismGradient)
                )
                .shadow(color: Color(hex: "#6366F1").opacity(0.35), radius: 10, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)

            // Navigation Items
            VStack(spacing: 3) {
                ForEach(StudioSection.allCases) { section in
                    let active = state.selectedSection == section
                    Button {
                        withAnimation(LoomDesign.snappySpring) {
                            state.selectedSection = section
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: section.sfSymbol)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(active ? Color(hex: "#22D3EE") : .white.opacity(0.62))
                                .frame(width: 20)
                            Text(section.rawValue)
                                .font(.system(size: 13, weight: active ? .semibold : .medium, design: .rounded))
                                .foregroundStyle(active ? .white : .white.opacity(0.74))
                            Spacer()
                            if section == .clipboard && !state.clipboardEntries.isEmpty {
                                Text("\(state.clipboardEntries.count)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(active ? Color.white.opacity(0.11) : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(active ? Color.white.opacity(0.16) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            // Local & Safe Privacy Badge
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: "#10B981"))
                    .frame(width: 7, height: 7)
                    .shadow(color: Color(hex: "#10B981"), radius: 4)
                VStack(alignment: .leading, spacing: 1) {
                    Text("100% Local & Private")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))
                    Text("Zero cloud • Zero telemetry")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.48))
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.05)))
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
        .frame(width: 222)
        .background(Color.black.opacity(0.24))
    }

    private var detailContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                switch state.selectedSection {
                case .overview: OverviewSectionView(state: state)
                case .ringStudio: RingStudioSectionView(state: state)
                case .telemetry: TelemetrySectionView(state: state)
                case .clipboard: ClipboardVaultSectionView(state: state)
                case .windowAudio: WindowAudioSectionView(state: state)
                case .tidyCleaner: TidyCleanerSectionView(state: state)
                case .settings: SettingsSectionView(state: state)
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Overview Section (Vorssaint Modular Switchboard + Live Summary)

struct OverviewSectionView: View {
    @Bindable var state: AppState
    @State private var isDropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Hero Header Banner
            GlassCard(padding: 20, cornerRadius: 22) {
                HStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text("LoomBx Studio")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("v1.0")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(hex: "#22D3EE"))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color(hex: "#22D3EE").opacity(0.16)))
                        }
                        Text("Radial file tools, Dynamic Notch Island, and modular Mac power utilities — unified and 100% local.")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.72))

                        HStack(spacing: 10) {
                            Button {
                                state.summonRingAtCursor(inspectFinder: true)
                            } label: {
                                Label("Launch Loom Ring", systemImage: "circle.hexagongrid.fill")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(hex: "#6366F1"))

                            Button {
                                withAnimation(LoomDesign.fluidSpring) {
                                    state.isIslandExpanded.toggle()
                                }
                            } label: {
                                Label("Toggle Notch Island", systemImage: "capsule.tophalf.filled")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                            }
                            .buttonStyle(.bordered)

                            Button {
                                state.toggleKeepAwake()
                            } label: {
                                Label(state.isKeepAwakeActive ? "Awake ON" : "Keep Awake", systemImage: "cup.and.saucer.fill")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                            }
                            .buttonStyle(.bordered)
                            .tint(state.isKeepAwakeActive ? Color(hex: "#F59E0B") : .secondary)
                        }
                        .padding(.top, 4)
                    }

                    Spacer()

                    // Drag-to-Ring Quick Drop Pad
                    VStack(spacing: 6) {
                        Image(systemName: "arrow.down.doc.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(isDropTargeted ? Color(hex: "#22D3EE") : .white.opacity(0.75))
                        Text("Drop Any File")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Opens tailored Loom Ring")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .frame(width: 170, height: 100)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isDropTargeted ? Color(hex: "#22D3EE").opacity(0.18) : Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                            )
                            .foregroundStyle(isDropTargeted ? Color(hex: "#22D3EE") : Color.white.opacity(0.24))
                    )
                    .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                        loadDroppedFiles(providers) { urls in
                            state.summonRingAtCursor(files: urls, inspectFinder: false)
                        }
                    }
                }
            }

            // Live Mini Telemetry Strip
            HStack(spacing: 12) {
                kpiMiniCard(title: "CPU Load", value: String(format: "%.1f%%", state.snapshot.cpuPercent), subtitle: state.snapshot.chipName, color: Color(hex: "#22D3EE"), values: state.cpuHistory)
                kpiMiniCard(title: "Memory", value: String(format: "%.1f / %.0f GB", state.snapshot.memoryUsedGB, state.snapshot.memoryTotalGB), subtitle: String(format: "%.0f%% active", state.snapshot.memoryPercent), color: Color(hex: "#A855F7"), values: state.memHistory)
                kpiMiniCard(title: "Disk Free", value: String(format: "%.0f GB", state.snapshot.diskFreeGB), subtitle: "Thermal: \(state.snapshot.thermalLabel)", color: Color(hex: "#10B981"), values: state.netHistory)
            }

            // Vorssaint Modular Architecture Switchboard
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Modular Power Suite")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(state.enabledModules.count) / \(LoomModule.allCases.count) active • Disabled modules use 0% CPU")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(LoomModule.allCases) { mod in
                        let enabled = state.isModuleEnabled(mod)
                        GlassCard(padding: 14, cornerRadius: 16) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(Color(hex: mod.accentHex).opacity(enabled ? 0.22 : 0.08))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: mod.sfSymbol)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(enabled ? Color(hex: mod.accentHex) : .white.opacity(0.35))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mod.title)
                                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(enabled ? .white : .white.opacity(0.5))
                                    Text(mod.subtitle)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .lineLimit(2)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { state.isModuleEnabled(mod) },
                                    set: { _ in state.toggleModule(mod) }
                                ))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .tint(Color(hex: mod.accentHex))
                            }
                        }
                    }
                }
            }
        }
    }

    private func kpiMiniCard(title: String, value: String, subtitle: String, color: Color, values: [Double]) -> some View {
        GlassCard(padding: 14, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Text(value)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                }
                SparklineView(values: values, tint: color)
                    .frame(height: 36)
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }
        }
    }
}

func loadDroppedFiles(_ providers: [NSItemProvider], onResolved: @escaping @MainActor ([URL]) -> Void) -> Bool {
    var matched = false
    for p in providers where p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
        matched = true
        p.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            var url: URL?
            if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else if let u = item as? URL {
                url = u
            }
            if let u = url {
                Task { @MainActor in onResolved([u]) }
            }
        }
    }
    return matched
}
