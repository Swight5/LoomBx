import AppKit
import LoomBxCore
import SwiftUI
import UniformTypeIdentifiers

/// Flagship LoomBx Context-Aware Radial Command Ring (inspired by & elevating Luma Ring).
/// Features 8 luminous Liquid Glass petals arranged around a drop-enabled prism hub,
/// live angle hover bloom, haptic feedback, inline quality/password popovers, and instant file drop!
struct RadialRingView: View {
    @Bindable var state: AppState
    @State private var hoveredIndex: Int? = nil
    @State private var isDropTargeted: Bool = false
    @State private var appeared: Bool = false
    @State private var ringAnchorView: NSView? = nil

    private let ringRadius: CGFloat = 136
    private let hubRadius: CGFloat = 68

    var body: some View {
        let actions = state.activeRingActions
        let accentColors = LoomDesign.themeAccent(for: state.ringTheme)

        ZStack {
            // Subtle ambient radial halo behind ring
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            accentColors[0].opacity(isDropTargeted ? 0.34 : 0.16),
                            accentColors[1].opacity(0.08),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 30,
                        endRadius: 210
                    )
                )
                .frame(width: 410, height: 410)
                .allowsHitTesting(false)

            // Outer translucent Liquid Glass track ring
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: accentColors + [accentColors[0]],
                        center: .center
                    ),
                    lineWidth: isDropTargeted ? 3.5 : 1.8
                )
                .opacity(isDropTargeted ? 0.95 : 0.48)
                .frame(width: ringRadius * 2 + 64, height: ringRadius * 2 + 64)
                .background(
                    Circle()
                        .fill(LoomDesign.glassBaseFill(for: state.ringTheme))
                        .frame(width: ringRadius * 2 + 64, height: ringRadius * 2 + 64)
                        .shadow(color: .black.opacity(0.5), radius: 28, x: 0, y: 12)
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                        .frame(width: ringRadius * 2 - 58, height: ringRadius * 2 - 58)
                )

            // 8 Precision Radial Petals
            ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                let angleDeg = Double(index) * (360.0 / Double(max(1, actions.count))) - 90.0
                let rad = angleDeg * .pi / 180.0
                let x = cos(rad) * ringRadius
                let y = sin(rad) * ringRadius
                let isHovered = hoveredIndex == index

                RadialPetalButton(
                    action: action,
                    isHovered: isHovered,
                    theme: state.ringTheme
                ) {
                    state.executeRingAction(action, anchorView: ringAnchorView)
                }
                .offset(x: appeared ? x : x * 0.45, y: appeared ? y : y * 0.45)
                .scaleEffect(appeared ? (isHovered ? 1.12 : 1.0) : 0.35)
                .opacity(appeared ? 1.0 : 0.0)
                .animation(
                    .spring(response: 0.30, dampingFraction: 0.78).delay(Double(index) * 0.015),
                    value: appeared
                )
                .animation(LoomDesign.snappySpring, value: isHovered)
                .onHover { hovering in
                    if hovering {
                        if hoveredIndex != index {
                            hoveredIndex = index
                            state.performHaptic(.alignment)
                        }
                    } else if hoveredIndex == index {
                        hoveredIndex = nil
                    }
                }
            }

            // Center Sculptural Prism Hub (Drop Zone + Live Preview + Context Indicator)
            centerHubView(actions: actions, accentColors: accentColors)

            // Optional Inline PDF Lock Passphrase Bar
            if state.pendingPDFEncryptURL != nil {
                pdfLockOverlay
                    .offset(y: 196)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if state.ringCategory == .image && !state.ringFiles.isEmpty && !state.isWindowSnapSubring {
                // Live Image Compression Quality Pill at Bottom of Ring
                compressionQualityPill
                    .offset(y: 196)
                    .transition(.opacity)
            } else {
                // Hint footer pill
                ringFooterPill
                    .offset(y: 196)
            }
        }
        .frame(width: 440, height: 470)
        .background(AnchorNSViewRepresentable(nsView: $ringAnchorView))
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers)
        }
        .onAppear {
            appeared = true
        }
        .onDisappear {
            appeared = false
            hoveredIndex = nil
        }
    }

    @ViewBuilder
    private func centerHubView(actions: [RingAction], accentColors: [Color]) -> some View {
        let activeAction: RingAction? = hoveredIndex.flatMap { idx in
            actions.indices.contains(idx) ? actions[idx] : nil
        }

        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.13, green: 0.17, blue: 0.30).opacity(0.96),
                            Color(red: 0.06, green: 0.08, blue: 0.15).opacity(0.98)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: hubRadius * 2, height: hubRadius * 2)
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    isDropTargeted ? Color(hex: "#22D3EE") : Color.white.opacity(0.38),
                                    Color.white.opacity(0.08)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: isDropTargeted ? 2.5 : 1.4
                        )
                )
                .shadow(color: Color.black.opacity(0.45), radius: 14, x: 0, y: 6)

            if state.isProcessingAction {
                VStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                    Text(state.activeActionTitle)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
            } else if let hovered = activeAction {
                VStack(spacing: 4) {
                    Image(systemName: hovered.sfSymbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color(hex: hovered.accentHex))
                    Text(hovered.title)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(hovered.subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.66))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            } else {
                VStack(spacing: 4) {
                    Image(systemName: state.isWindowSnapSubring ? "macwindow.on.rectangle" : state.ringCategory.sfSymbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(colors: [accentColors[0], accentColors[1]], startPoint: .top, endPoint: .bottom)
                        )
                    Text(state.isWindowSnapSubring ? "Snap Grid" : state.ringCategory.displayName)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(hubSubtitle)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
            }
        }
        .contentShape(Circle())
        .onTapGesture {
            if state.isWindowSnapSubring {
                withAnimation(LoomDesign.fluidSpring) {
                    state.isWindowSnapSubring = false
                }
            } else if !state.ringFiles.isEmpty {
                withAnimation(LoomDesign.fluidSpring) {
                    state.ringFiles = []
                }
            } else {
                state.dismissRing()
            }
        }
        .help(state.isWindowSnapSubring ? "Click to return to main ring" : (state.ringFiles.isEmpty ? "Drop files here or click to dismiss" : "Click to clear file context"))
    }

    private var hubSubtitle: String {
        if state.isWindowSnapSubring { return "Click to go back" }
        if isDropTargeted { return "Release to Loom" }
        if state.ringFiles.isEmpty { return "Drop files • Esc" }
        if state.ringFiles.count == 1 {
            return state.ringFiles[0].lastPathComponent
        }
        return "\(state.ringFiles.count) items selected"
    }

    private var compressionQualityPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color(hex: "#22D3EE"))
            Text("Quality \(Int(state.compressionQuality * 100))%")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))
                .monospacedDigit()
            Slider(value: $state.compressionQuality, in: 0.35...0.95, step: 0.05)
                .frame(width: 96)
                .controlSize(.mini)
                .tint(Color(hex: "#22D3EE"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.75)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
    }

    private var pdfLockOverlay: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .foregroundStyle(Color(hex: "#F97316"))
            SecureField("AES-256 Passphrase", text: $state.pdfPasswordInput)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .frame(width: 150)
                .onSubmit { state.submitPDFEncryption() }
            Button("Lock") {
                state.submitPDFEncryption()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(Color(hex: "#F97316"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Capsule().fill(Color.black.opacity(0.86)))
        .overlay(Capsule().strokeBorder(Color(hex: "#F97316").opacity(0.5), lineWidth: 1))
    }

    private var ringFooterPill: some View {
        HStack(spacing: 10) {
            Label("LoomBx", systemImage: "sparkles")
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))
            Text("•")
                .foregroundStyle(.white.opacity(0.35))
            Text(state.ringFiles.isEmpty ? "Drag files onto ring or pick a quick tool" : "100% Local Processing")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
            Button {
                chooseFilesManually()
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: "#22D3EE"))
            }
            .buttonStyle(.plain)
            .help("Load files into Loom Ring")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.72)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
    }

    private func chooseFilesManually() {
        let openPanel = NSOpenPanel()
        openPanel.allowsMultipleSelection = true
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = true
        openPanel.prompt = "Load into Loom Ring"
        if openPanel.runModal() == .OK, !openPanel.urls.isEmpty {
            state.attachFilesToRing(openPanel.urls)
        }
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        var matched = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            matched = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var resolved: URL?
                if let data = item as? Data {
                    resolved = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolved = url
                }
                if let url = resolved {
                    Task { @MainActor in
                        if !state.ringFiles.contains(url) {
                            state.ringFiles.append(url)
                        }
                    }
                }
            }
        }
        return matched
    }
}

private struct RadialPetalButton: View {
    let action: RingAction
    let isHovered: Bool
    let theme: RingTheme
    let onTap: () -> Void

    var body: some View {
        let accent = Color(hex: action.accentHex)

        Button(action: onTap) {
            VStack(spacing: 3) {
                Image(systemName: action.sfSymbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isHovered ? .white : accent)
                    .shadow(color: accent.opacity(isHovered ? 0.85 : 0.35), radius: isHovered ? 8 : 3)
                Text(action.title)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(isHovered ? 1.0 : 0.86))
                    .lineLimit(1)
            }
            .frame(width: 72, height: 72)
            .background(
                Circle()
                    .fill(
                        isHovered
                            ? LinearGradient(colors: [accent.opacity(0.88), accent.opacity(0.52)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            : LinearGradient(colors: [Color.white.opacity(0.11), Color.white.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
            )
            .overlay(
                Circle()
                    .strokeBorder(
                        isHovered ? Color.white.opacity(0.85) : accent.opacity(0.38),
                        lineWidth: isHovered ? 1.8 : 1.0
                    )
            )
            .shadow(color: isHovered ? accent.opacity(0.52) : Color.black.opacity(0.28), radius: isHovered ? 14 : 6, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

private struct AnchorNSViewRepresentable: NSViewRepresentable {
    @Binding var nsView: NSView?
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async { self.nsView = v }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
