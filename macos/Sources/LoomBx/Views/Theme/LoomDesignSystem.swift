import AppKit
import LoomBxCore
import SwiftUI

/// Premium Liquid Glass design tokens, vibrancy wrapper, and fluid spring presets for LoomBx.
enum LoomDesign {
    static let fluidSpring = Animation.spring(response: 0.34, dampingFraction: 0.84)
    static let snappySpring = Animation.spring(response: 0.24, dampingFraction: 0.88)
    static let momentumSpring = Animation.spring(response: 0.38, dampingFraction: 0.78)

    static let prismGradient = LinearGradient(
        colors: [
            Color(hex: "#22D3EE"),
            Color(hex: "#6366F1"),
            Color(hex: "#D946EF"),
            Color(hex: "#F59E0B")
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func themeAccent(for theme: RingTheme) -> [Color] {
        switch theme {
        case .liquidPrism:
            [Color(hex: "#22D3EE"), Color(hex: "#6366F1"), Color(hex: "#D946EF"), Color(hex: "#F59E0B")]
        case .obsidianPro:
            [Color(hex: "#38BDF8"), Color(hex: "#2563EB"), Color(hex: "#1E40AF"), Color(hex: "#0EA5E9")]
        case .auroraMist:
            [Color(hex: "#2DD4BF"), Color(hex: "#818CF8"), Color(hex: "#C084FC"), Color(hex: "#34D399")]
        case .graphitePure:
            [Color.white.opacity(0.92), Color.white.opacity(0.62), Color.white.opacity(0.45), Color.white.opacity(0.8)]
        }
    }

    static func glassBaseFill(for theme: RingTheme) -> Color {
        switch theme {
        case .liquidPrism: Color(red: 0.06, green: 0.08, blue: 0.14).opacity(0.84)
        case .obsidianPro: Color(red: 0.04, green: 0.05, blue: 0.09).opacity(0.90)
        case .auroraMist: Color(red: 0.07, green: 0.10, blue: 0.18).opacity(0.80)
        case .graphitePure: Color(red: 0.11, green: 0.11, blue: 0.13).opacity(0.86)
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
        } else {
            r = 0.2; g = 0.7; b = 1.0
        }
        self.init(red: r, green: g, blue: b)
    }
}

/// Native macOS NSVisualEffectView wrapper for authentic Liquid Glass vibrancy.
struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var cornerRadius: CGFloat = 0

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = cornerRadius > 0
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.layer?.cornerRadius = cornerRadius
        nsView.layer?.masksToBounds = cornerRadius > 0
    }
}

/// Reusable Liquid Glass elevated card surface with crisp top-lit specular border.
struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 18
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.08), Color.white.opacity(0.02)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(0.24), radius: 14, x: 0, y: 8)
    }
}

/// Crisp vector sparkline chart for real-time CPU / Memory / Network monitoring.
struct SparklineView: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let count = max(2, values.count)
            let step = w / CGFloat(count - 1)

            ZStack {
                Path { path in
                    guard !values.isEmpty else { return }
                    path.move(to: CGPoint(x: 0, y: h))
                    for (idx, val) in values.enumerated() {
                        let clamped = min(100, max(0, val)) / 100.0
                        let x = CGFloat(idx) * step
                        let y = h - (CGFloat(clamped) * (h - 6)) - 3
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [tint.opacity(0.32), tint.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    for (idx, val) in values.enumerated() {
                        let clamped = min(100, max(0, val)) / 100.0
                        let x = CGFloat(idx) * step
                        let y = h - (CGFloat(clamped) * (h - 6)) - 3
                        if idx == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
