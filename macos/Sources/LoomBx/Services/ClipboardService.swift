import AppKit
import Foundation
import LoomBxCore

/// 100% local clipboard history monitor with automatic hex color & URL detection.
@MainActor
final class ClipboardService {
    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private let maxEntries = 60

    func start(onNewEntry: @escaping @MainActor (ClipboardEntry) -> Void) {
        stop()
        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.9, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll(onNewEntry: onNewEntry)
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        lastChangeCount = pb.changeCount
    }

    private func poll(onNewEntry: @MainActor (ClipboardEntry) -> Void) {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        guard let raw = pb.string(forType: .string) else { return }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 32_000 else { return }

        let sourceApp = NSWorkspace.shared.frontmostApplication?.localizedName ?? "macOS"
        let (kind, hex) = classify(trimmed)
        let preview = trimmed
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
            .prefix(140)

        let entry = ClipboardEntry(
            kind: kind,
            content: raw,
            preview: String(preview),
            hexColor: hex,
            sourceApp: sourceApp
        )
        onNewEntry(entry)
    }

    private func classify(_ text: String) -> (ClipboardItemKind, String?) {
        let hexPattern = /^#?[0-9A-Fa-f]{6}$/
        if text.wholeMatch(of: hexPattern) != nil {
            let normalized = text.hasPrefix("#") ? text.uppercased() : "#\(text.uppercased())"
            return (.colorHex, normalized)
        }
        if let url = URL(string: text), let scheme = url.scheme, ["http", "https", "file", "ssh"].contains(scheme.lowercased()) {
            return (.url, nil)
        }
        if text.contains("func ") || text.contains("import ") || text.contains("const ") || text.contains("{") && text.contains("}") {
            return (.code, nil)
        }
        return (.text, nil)
    }
}
