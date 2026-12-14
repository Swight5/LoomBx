import AppKit
import Foundation
import LoomBxCore
import Testing

@Suite("LoomBxCore Verification")
struct LoomBxCoreTests {

    @Test("Categorizes files accurately across media, docs, apps, and system")
    func fileCategorization() {
        #expect(FileCategory.categorize(urls: []) == .system)
        #expect(FileCategory.categorize(url: URL(fileURLWithPath: "/tmp/shot.png")) == .image)
        #expect(FileCategory.categorize(url: URL(fileURLWithPath: "/tmp/photo.HEIC")) == .image)
        #expect(FileCategory.categorize(url: URL(fileURLWithPath: "/tmp/deck.pdf")) == .pdf)
        #expect(FileCategory.categorize(url: URL(fileURLWithPath: "/tmp/clip.mp4")) == .video)
        #expect(FileCategory.categorize(url: URL(fileURLWithPath: "/tmp/song.flac")) == .audio)
        #expect(FileCategory.categorize(url: URL(fileURLWithPath: "/Applications/Safari.app")) == .appBundle)
    }

    @Test("Every radial ring context yields 8 well-formed petals")
    func ringCatalogCompleteness() {
        for cat in FileCategory.allCases {
            let single = RingCatalog.actions(for: cat, fileCount: 1)
            #expect(single.count == 8)
            let multi = RingCatalog.actions(for: cat, fileCount: 3)
            #expect(multi.count == 8)
        }
        #expect(RingCatalog.windowSnapActions.count == 8)

        let multiImg = RingCatalog.actions(for: .image, fileCount: 2)
        #expect(multiImg.contains { $0.kind == .imagesToPDF })
    }

    @Test("Local FileEngine converts, compresses, resizes, scrubs EXIF, zips, hashes, and creates PDF")
    func fileEngineEndToEnd() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("LoomBxTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        // Create a real 128x128 synthetic PNG
        let srcPNG = tmp.appendingPathComponent("sample.png")
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 128,
            pixelsHigh: 128,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.systemTeal.setFill()
        NSRect(x: 0, y: 0, width: 128, height: 128).fill()
        NSGraphicsContext.restoreGraphicsState()
        let pngData = try #require(rep.representation(using: .png, properties: [:]))
        try pngData.write(to: srcPNG)

        let engine = FileEngine()

        let jpgRes = try engine.convertImages([srcPNG], to: .jpeg, ext: "jpg", quality: 0.85)
        #expect(jpgRes.outputURLs.count == 1)
        #expect(FileManager.default.fileExists(atPath: jpgRes.outputURLs[0].path))

        let resizeRes = try engine.resizeImages([srcPNG], scaleFactor: 0.5)
        #expect(resizeRes.outputURLs.count == 1)

        let scrubRes = try engine.scrubEXIF([srcPNG])
        #expect(scrubRes.outputURLs.count == 1)

        let pdfRes = try engine.imagesToPDF([srcPNG])
        let pdfURL = try #require(pdfRes.outputURLs.first)
        #expect(FileManager.default.fileExists(atPath: pdfURL.path))

        let encRes = try engine.encryptPDF(pdfURL, password: "local-secret-password")
        #expect(encRes.outputURLs.count == 1)

        let zipRes = try engine.createZIP(from: [srcPNG])
        #expect(zipRes.outputURLs.count == 1)

        let hashRes = try engine.computeSHA256(for: srcPNG)
        #expect((hashRes.clipboardText ?? "").count == 64)
    }

    @Test("Folder Tidy organizes files into buckets and cleanly undoes")
    func folderTidyAndUndo() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("LoomBxTidy-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let img = dir.appendingPathComponent("shot.png")
        let doc = dir.appendingPathComponent("notes.pdf")
        let code = dir.appendingPathComponent("main.swift")
        try Data("a".utf8).write(to: img)
        try Data("b".utf8).write(to: doc)
        try Data("c".utf8).write(to: code)

        let tidy = TidyAndCleanerEngine()
        let plan = try tidy.planTidy(folder: dir)
        #expect(plan.count == 3)

        let moved = try tidy.applyTidy(folder: dir, moves: plan)
        #expect(moved == 3)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Images/shot.png").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Documents/notes.pdf").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Code/main.swift").path))

        let restored = try tidy.undoLastTidy(folder: dir)
        #expect(restored == 3)
        #expect(FileManager.default.fileExists(atPath: img.path))
        #expect(FileManager.default.fileExists(atPath: doc.path))
        #expect(FileManager.default.fileExists(atPath: code.path))
    }

    @Test("SystemTelemetryCollector reports valid local hardware stats")
    func systemTelemetrySanity() {
        let collector = SystemTelemetryCollector()
        let snap = collector.sample()
        #expect(snap.memoryTotalGB > 1.0)
        #expect(snap.diskTotalGB > 1.0)
        #expect(!snap.chipName.isEmpty)
    }
}
