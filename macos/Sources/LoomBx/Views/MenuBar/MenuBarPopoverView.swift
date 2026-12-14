import AppKit
import LoomBxCore
import SwiftUI

/// Crisp Menu Bar popover for instant 1-click control over LoomBx Ring, Island, Keep Awake, and Tools.
struct MenuBarPopoverView: View {
    @Bindable var state: AppState
    let closePopover: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Circle().fill(LoomDesign.prismGradient).frame(width: 10, height: 10)
                    Text("LoomBx")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(String(format: "CPU %.0f%% • RAM %.1fG", state.snapshot.cpuPercent, state.snapshot.memoryUsedGB))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
            }

            // Primary Actions
            Button {
                closePopover()
                state.summonRingAtCursor(inspectFinder: true)
            } label: {
                HStack {
                    Image(systemName: "circle.hexagongrid.fill")
                    Text("Summon Loom Radial Ring")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    Spacer()
                    Text("⌥ Space")
                        .font(.system(size: 10, design: .monospaced))
                        .opacity(0.8)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(LoomDesign.prismGradient))
            }
            .buttonStyle(.plain)

            // Quick Utility Grid
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                miniTile(title: state.isKeepAwakeActive ? "Awake ON" : "Keep Awake", icon: "cup.and.saucer.fill", active: state.isKeepAwakeActive) {
                    state.toggleKeepAwake()
                }
                miniTile(title: "Color Loupe", icon: "eyedropper.halffull", active: false) {
                    closePopover(); state.runColorLoupe()
                }
                miniTile(title: "Screen OCR", icon: "text.viewfinder", active: false) {
                    closePopover()
                    Task {
                        let res = await state.finderBridge.captureScreenRegionOCR()
                        if let t = res.clipboardText { state.clipboardService.copyToPasteboard(t) }
                        state.showToast(title: res.title, detail: res.detail, isError: res.isError)
                    }
                }
                miniTile(title: state.isMicMuted ? "Mic Muted" : "Mute Mic", icon: state.isMicMuted ? "mic.slash.fill" : "mic.fill", active: state.isMicMuted) {
                    state.toggleMicMute()
                }
            }

            Divider().overlay(Color.white.opacity(0.1))

            HStack {
                Button("Open LoomBx Studio") {
                    closePopover()
                    state.onRequestOpenStudio?(.overview)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(14)
        .frame(width: 284)
        .background(Color(red: 0.07, green: 0.09, blue: 0.14))
        .preferredColorScheme(.dark)
    }

    private func miniTile(title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 11.5))
                Text(title).font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(active ? .black : .white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(active ? Color(hex: "#F59E0B") : Color.white.opacity(0.09)))
        }
        .buttonStyle(.plain)
    }
}
