import AppKit
import Foundation
import ImageIO
import LoomBxCore

/// Bridges Finder selection, Screen OCR region capture, native Color Loupe, and Share Sheet.
@MainActor
final class FinderBridgeService {
    /// Returns files currently selected in Finder (if Finder is active or has an active selection).
    func activeFinderSelection() -> [URL] {
        let script = """
        tell application "Finder"
            set sel to selection
            if (count of sel) is 0 then return ""
            set outList to {}
            repeat with f in sel
                set end of outList to POSIX path of (f as alias)
            end repeat
            set AppleScript's text item delimiters to linefeed
            return outList as string
        end tell
        """
        var err: NSDictionary?
        guard let appleScript = NSAppleScript(source: script) else { return [] }
        let res = appleScript.executeAndReturnError(&err)
        guard err == nil, let raw = res.stringValue, !raw.isEmpty else { return [] }
        return raw
            .split(separator: "\n")
            .map { URL(fileURLWithPath: String($0)) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Launches native macOS color loupe (`NSColorSampler`) and returns formatted color swatch.
    func pickScreenColor(completion: @escaping @MainActor (ColorSwatch?) -> Void) {
        let sampler = NSColorSampler()
        sampler.show { selectedColor in
            guard let color = selectedColor?.usingColorSpace(.sRGB) else {
                Task { @MainActor in completion(nil) }
                return
            }
            let r = Int(round(color.redComponent * 255))
            let g = Int(round(color.greenComponent * 255))
            let b = Int(round(color.blueComponent * 255))
            let hex = String(format: "#%02X%02X%02X", r, g, b)
            let rgb = "rgb(\(r), \(g), \(b))"
            let swift = String(format: "Color(red: %.3f, green: %.3f, blue: %.3f)", color.redComponent, color.greenComponent, color.blueComponent)
            let swatch = ColorSwatch(hex: hex, rgb: rgb, swiftCode: swift)
            Task { @MainActor in completion(swatch) }
        }
    }

    /// Interactive screen region capture → Vision on-device OCR → clipboard text.
    func captureScreenRegionOCR() async -> FileOperationResult {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("loombx-ocr-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tmp) }

        let status: Int32 = await Task.detached(priority: .userInitiated) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-i", "-x", tmp.path]
            do {
                try p.run()
                p.waitUntilExit()
                return p.terminationStatus
            } catch {
                return -1
            }
        }.value

        guard status == 0, FileManager.default.fileExists(atPath: tmp.path) else {
            return FileOperationResult(title: "Screen OCR Cancelled", detail: "No screen region captured.", isError: true)
        }

        return await Task.detached(priority: .userInitiated) {
            let engine = FileEngine()
            do {
                return try engine.recognizeText(in: [tmp])
            } catch {
                return FileOperationResult(title: "OCR Failed", detail: error.localizedDescription, isError: true)
            }
        }.value
    }

    /// Opens native macOS Share / AirDrop picker for given files.
    func presentShareSheet(for urls: [URL], relativeTo view: NSView?) {
        guard !urls.isEmpty, let targetView = view else { return }
        let picker = NSSharingServicePicker(items: urls)
        picker.show(relativeTo: targetView.bounds, of: targetView, preferredEdge: .minY)
    }

    func revealInFinder(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }
}
