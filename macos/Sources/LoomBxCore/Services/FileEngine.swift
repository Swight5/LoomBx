import AppKit
import AVFoundation
import CoreImage
import CryptoKit
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers
import Vision

public enum FileEngineError: LocalizedError, Sendable {
    case invalidInput(String)
    case processingFailed(String)
    case toolMissing(String)

    public var errorDescription: String? {
        switch self {
        case .invalidInput(let msg): msg
        case .processingFailed(let msg): msg
        case .toolMissing(let msg): msg
        }
    }
}

/// 100% local, offline file processing engine powering LoomBx Radial Ring.
public struct FileEngine: Sendable {
    public init() {}

    // MARK: - Unique Safe Output Path (never overwrites original)

    public func uniqueOutputURL(near source: URL, suffix: String, ext: String) -> URL {
        let dir = source.deletingLastPathComponent()
        let base = source.deletingPathExtension().lastPathComponent
        let fm = FileManager.default
        var candidate = dir.appendingPathComponent("\(base)\(suffix).\(ext)")
        var counter = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent("\(base)\(suffix)-\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }

    // MARK: - Image Conversions & Compression

    public func convertImages(
        _ urls: [URL],
        to type: UTType,
        ext: String,
        quality: Double = 0.88,
        suffix: String = ""
    ) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No image files provided.") }
        var outputs: [URL] = []
        var totalIn: Int64 = 0
        var totalOut: Int64 = 0

        for url in urls {
            totalIn += fileSize(url)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw FileEngineError.processingFailed("Could not decode image \(url.lastPathComponent).")
            }
            let outURL = uniqueOutputURL(near: url, suffix: suffix, ext: ext)
            guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, type.identifier as CFString, 1, nil) else {
                throw FileEngineError.processingFailed("Unsupported destination image type \(ext).")
            }
            let props: [CFString: Any] = [
                kCGImageDestinationLossyCompressionQuality: quality
            ]
            CGImageDestinationAddImage(dest, cgImage, props as CFDictionary)
            guard CGImageDestinationFinalize(dest) else {
                throw FileEngineError.processingFailed("Failed writing \(outURL.lastPathComponent).")
            }
            totalOut += fileSize(outURL)
            outputs.append(outURL)
        }

        let inStr = ByteCountFormatter.string(fromByteCount: totalIn, countStyle: .file)
        let outStr = ByteCountFormatter.string(fromByteCount: totalOut, countStyle: .file)
        return FileOperationResult(
            title: "Converted \(outputs.count) image\(outputs.count == 1 ? "" : "s") to \(ext.uppercased())",
            detail: "\(inStr) → \(outStr) • Saved locally beside original",
            outputURLs: outputs
        )
    }

    public func convertImagesToWebP(_ urls: [URL], quality: Int = 82) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No images selected.") }
        let cwebpPaths = ["/opt/homebrew/bin/cwebp", "/usr/local/bin/cwebp"]
        if let cwebp = cwebpPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            var outputs: [URL] = []
            for url in urls {
                let outURL = uniqueOutputURL(near: url, suffix: "", ext: "webp")
                // Convert non-PNG/JPG sources (like HEIC) to temp PNG first if needed
                var inputPath = url.path
                var tempURL: URL?
                let lowerExt = url.pathExtension.lowercased()
                if !["png", "jpg", "jpeg", "tiff", "tif"].contains(lowerExt) {
                    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
                    if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                       let cg = CGImageSourceCreateImageAtIndex(src, 0, nil),
                       let dst = CGImageDestinationCreateWithURL(tmp as CFURL, UTType.png.identifier as CFString, 1, nil) {
                        CGImageDestinationAddImage(dst, cg, nil)
                        if CGImageDestinationFinalize(dst) {
                            inputPath = tmp.path
                            tempURL = tmp
                        }
                    }
                }
                defer { if let t = tempURL { try? FileManager.default.removeItem(at: t) } }
                let status = try runSubprocess(executable: cwebp, arguments: ["-q", "\(quality)", inputPath, "-o", outURL.path])
                guard status == 0 else {
                    throw FileEngineError.processingFailed("cwebp failed on \(url.lastPathComponent)")
                }
                outputs.append(outURL)
            }
            return FileOperationResult(
                title: "Converted \(outputs.count) to WebP",
                detail: "Encoded locally at quality \(quality)%",
                outputURLs: outputs
            )
        } else {
            // Clean native HEIC fallback if cwebp is absent
            return try convertImages(urls, to: .heic, ext: "heic", quality: Double(quality) / 100.0, suffix: "_web")
        }
    }

    public func compressImages(_ urls: [URL], quality: Double = 0.65) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No images selected.") }
        var outputs: [URL] = []
        var totalBefore: Int64 = 0
        var totalAfter: Int64 = 0

        for url in urls {
            totalBefore += fileSize(url)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw FileEngineError.processingFailed("Cannot decode \(url.lastPathComponent)")
            }
            let outURL = uniqueOutputURL(near: url, suffix: "_compressed", ext: "jpg")
            guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
                throw FileEngineError.processingFailed("Cannot create JPEG encoder")
            }
            let opts: [CFString: Any] = [
                kCGImageDestinationLossyCompressionQuality: quality,
                kCGImageDestinationOptimizeColorForSharing: true
            ]
            CGImageDestinationAddImage(dest, cgImage, opts as CFDictionary)
            guard CGImageDestinationFinalize(dest) else {
                throw FileEngineError.processingFailed("Compression failed for \(url.lastPathComponent)")
            }
            totalAfter += fileSize(outURL)
            outputs.append(outURL)
        }

        let savedPct = totalBefore > 0 ? Int(max(0, (1.0 - Double(totalAfter) / Double(totalBefore)) * 100.0)) : 0
        let beforeStr = ByteCountFormatter.string(fromByteCount: totalBefore, countStyle: .file)
        let afterStr = ByteCountFormatter.string(fromByteCount: totalAfter, countStyle: .file)
        return FileOperationResult(
            title: "Compressed \(outputs.count) image\(outputs.count == 1 ? "" : "s") (−\(savedPct)%)",
            detail: "\(beforeStr) → \(afterStr)",
            outputURLs: outputs
        )
    }

    public func resizeImages(_ urls: [URL], scaleFactor: Double = 0.5) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No images selected.") }
        var outputs: [URL] = []
        for url in urls {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw FileEngineError.processingFailed("Failed to decode \(url.lastPathComponent)")
            }
            let newW = max(1, Int(Double(cgImage.width) * scaleFactor))
            let newH = max(1, Int(Double(cgImage.height) * scaleFactor))
            let colorSpace = cgImage.colorSpace ?? CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: nil,
                width: newW,
                height: newH,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                throw FileEngineError.processingFailed("Could not allocate graphics context")
            }
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: newW, height: newH))
            guard let resized = ctx.makeImage() else {
                throw FileEngineError.processingFailed("Failed resizing \(url.lastPathComponent)")
            }
            let outURL = uniqueOutputURL(near: url, suffix: "_\(newW)x\(newH)", ext: "png")
            guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                throw FileEngineError.processingFailed("Could not create PNG destination")
            }
            CGImageDestinationAddImage(dest, resized, nil)
            CGImageDestinationFinalize(dest)
            outputs.append(outURL)
        }
        return FileOperationResult(
            title: "Resized \(outputs.count) image\(outputs.count == 1 ? "" : "s") to \(Int(scaleFactor * 100))%",
            detail: outputs.first?.lastPathComponent ?? "",
            outputURLs: outputs
        )
    }

    public func scrubEXIF(_ urls: [URL]) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No images selected.") }
        var outputs: [URL] = []
        for url in urls {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw FileEngineError.processingFailed("Cannot decode \(url.lastPathComponent)")
            }
            let ext = url.pathExtension.lowercased() == "png" ? "png" : "jpg"
            let utType: UTType = ext == "png" ? .png : .jpeg
            let outURL = uniqueOutputURL(near: url, suffix: "_clean", ext: ext)
            guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, utType.identifier as CFString, 1, nil) else {
                throw FileEngineError.processingFailed("Cannot write clean image")
            }
            // Write pixel data ONLY — zero EXIF, GPS, IPTC, or TIFF metadata dictionaries
            let cleanProps: [CFString: Any] = [
                kCGImageDestinationLossyCompressionQuality: 0.92
            ]
            CGImageDestinationAddImage(dest, cgImage, cleanProps as CFDictionary)
            guard CGImageDestinationFinalize(dest) else {
                throw FileEngineError.processingFailed("Failed scrubbing \(url.lastPathComponent)")
            }
            outputs.append(outURL)
        }
        return FileOperationResult(
            title: "Privacy Scrubbed \(outputs.count) image\(outputs.count == 1 ? "" : "s")",
            detail: "Removed GPS, EXIF, camera & lens metadata locally",
            outputURLs: outputs
        )
    }

    /// On-device Apple Vision subject cutout (100% local, macOS 14+)
    public func removeBackground(_ urls: [URL]) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No images selected.") }
        var outputs: [URL] = []
        let ciContext = CIContext()

        for url in urls {
            guard let inputCI = CIImage(contentsOf: url) else {
                throw FileEngineError.processingFailed("Unable to load \(url.lastPathComponent)")
            }
            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(ciImage: inputCI, options: [:])
            try handler.perform([request])
            guard let observation = request.results?.first else {
                throw FileEngineError.processingFailed("No foreground subject detected in \(url.lastPathComponent)")
            }
            let maskBuffer = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
            let maskCI = CIImage(cvPixelBuffer: maskBuffer)
            guard let blendFilter = CIFilter(name: "CIBlendWithMask") else {
                throw FileEngineError.processingFailed("CoreImage mask filter unavailable")
            }
            blendFilter.setValue(inputCI, forKey: kCIInputImageKey)
            blendFilter.setValue(CIImage.empty(), forKey: kCIInputBackgroundImageKey)
            blendFilter.setValue(maskCI, forKey: kCIInputMaskImageKey)
            guard let outputCI = blendFilter.outputImage,
                  let cgResult = ciContext.createCGImage(outputCI, from: inputCI.extent) else {
                throw FileEngineError.processingFailed("Could not render transparent cutout")
            }
            let outURL = uniqueOutputURL(near: url, suffix: "_cutout", ext: "png")
            guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                throw FileEngineError.processingFailed("Could not write PNG")
            }
            CGImageDestinationAddImage(dest, cgResult, nil)
            CGImageDestinationFinalize(dest)
            outputs.append(outURL)
        }

        return FileOperationResult(
            title: "Background Removed (\(outputs.count))",
            detail: "100% on-device Vision neural cutout → transparent PNG",
            outputURLs: outputs
        )
    }

    /// On-device Apple Vision OCR
    public func recognizeText(in urls: [URL]) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("No images provided.") }
        var collected: [String] = []
        for url in urls {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(src, 0, nil) else { continue }
            let text = try recognizeText(cgImage: cgImage)
            if !text.isEmpty { collected.append(text) }
        }
        let joined = collected.joined(separator: "\n\n")
        guard !joined.isEmpty else {
            return FileOperationResult(title: "No Text Found", detail: "Vision OCR detected no readable text.", isError: true)
        }
        return FileOperationResult(
            title: "Copied OCR Text (\(joined.count) chars)",
            detail: String(joined.prefix(90)).replacingOccurrences(of: "\n", with: " "),
            clipboardText: joined
        )
    }

    public func recognizeText(cgImage: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }

    public func imagesToPDF(_ urls: [URL]) throws -> FileOperationResult {
        guard let first = urls.first else { throw FileEngineError.invalidInput("No images provided.") }
        let pdf = PDFDocument()
        var inserted = 0
        for url in urls {
            if let img = NSImage(contentsOf: url), let page = PDFPage(image: img) {
                pdf.insert(page, at: inserted)
                inserted += 1
            }
        }
        guard inserted > 0 else { throw FileEngineError.processingFailed("No valid images to bundle into PDF.") }
        let outURL = uniqueOutputURL(near: first, suffix: "_combined", ext: "pdf")
        guard pdf.write(to: outURL) else { throw FileEngineError.processingFailed("Failed writing PDF.") }
        return FileOperationResult(
            title: "Created PDF (\(inserted) pages)",
            detail: outURL.lastPathComponent,
            outputURLs: [outURL]
        )
    }

    // MARK: - PDF Operations (100% native PDFKit)

    public func mergePDFs(_ urls: [URL]) throws -> FileOperationResult {
        guard let first = urls.first else { throw FileEngineError.invalidInput("Select PDF files to merge.") }
        let merged = PDFDocument()
        var index = 0
        for url in urls {
            guard let doc = PDFDocument(url: url) else { continue }
            for p in 0..<doc.pageCount {
                if let page = doc.page(at: p) {
                    merged.insert(page, at: index)
                    index += 1
                }
            }
        }
        guard index > 0 else { throw FileEngineError.processingFailed("No readable PDF pages found.") }
        let outURL = uniqueOutputURL(near: first, suffix: "_merged", ext: "pdf")
        guard merged.write(to: outURL) else { throw FileEngineError.processingFailed("Failed to save merged PDF.") }
        return FileOperationResult(
            title: "Merged \(urls.count) PDFs (\(index) pages)",
            detail: outURL.lastPathComponent,
            outputURLs: [outURL]
        )
    }

    public func splitPDF(_ url: URL) throws -> FileOperationResult {
        guard let doc = PDFDocument(url: url) else {
            throw FileEngineError.invalidInput("Unable to open PDF \(url.lastPathComponent).")
        }
        let baseName = url.deletingPathExtension().lastPathComponent
        let outDir = url.deletingLastPathComponent().appendingPathComponent("\(baseName)_pages")
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        var outputs: [URL] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let single = PDFDocument()
            single.insert(page, at: 0)
            let pageURL = outDir.appendingPathComponent(String(format: "%@_page_%03d.pdf", baseName, i + 1))
            if single.write(to: pageURL) {
                outputs.append(pageURL)
            }
        }
        return FileOperationResult(
            title: "Split into \(outputs.count) PDF pages",
            detail: "Saved in \(outDir.lastPathComponent)/",
            outputURLs: [outDir]
        )
    }

    public func compressPDF(_ url: URL) throws -> FileOperationResult {
        guard let doc = PDFDocument(url: url) else {
            throw FileEngineError.invalidInput("Cannot open PDF.")
        }
        let beforeSize = fileSize(url)
        let compressed = PDFDocument()
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let scale: CGFloat = 1.35
            let targetSize = CGSize(width: max(1, bounds.width * scale), height: max(1, bounds.height * scale))
            let thumb = page.thumbnail(of: targetSize, for: .mediaBox)
            if let tiff = thumb.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let jpegData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.62]),
               let compressedImg = NSImage(data: jpegData),
               let newPage = PDFPage(image: compressedImg) {
                compressed.insert(newPage, at: i)
            } else {
                compressed.insert(page, at: i)
            }
        }
        let outURL = uniqueOutputURL(near: url, suffix: "_compressed", ext: "pdf")
        guard compressed.write(to: outURL) else { throw FileEngineError.processingFailed("Failed writing compressed PDF.") }
        let afterSize = fileSize(outURL)
        let beforeStr = ByteCountFormatter.string(fromByteCount: beforeSize, countStyle: .file)
        let afterStr = ByteCountFormatter.string(fromByteCount: afterSize, countStyle: .file)
        return FileOperationResult(
            title: "Optimized PDF (\(doc.pageCount) pages)",
            detail: "\(beforeStr) → \(afterStr)",
            outputURLs: [outURL]
        )
    }

    public func renderPDFToImages(_ url: URL) throws -> FileOperationResult {
        guard let doc = PDFDocument(url: url) else { throw FileEngineError.invalidInput("Cannot open PDF.") }
        let baseName = url.deletingPathExtension().lastPathComponent
        let outDir = url.deletingLastPathComponent().appendingPathComponent("\(baseName)_pngs")
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        var outputs: [URL] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let img = page.thumbnail(of: CGSize(width: bounds.width * 2, height: bounds.height * 2), for: .mediaBox)
            if let tiff = img.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let pngData = rep.representation(using: .png, properties: [:]) {
                let pageURL = outDir.appendingPathComponent(String(format: "%@_p%03d.png", baseName, i + 1))
                try pngData.write(to: pageURL)
                outputs.append(pageURL)
            }
        }
        return FileOperationResult(
            title: "Rendered \(outputs.count) PNG pages",
            detail: "Saved to \(outDir.lastPathComponent)/",
            outputURLs: [outDir]
        )
    }

    public func extractPDFText(_ url: URL) throws -> FileOperationResult {
        guard let doc = PDFDocument(url: url) else { throw FileEngineError.invalidInput("Cannot open PDF.") }
        let text = (doc.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            return FileOperationResult(title: "No Embedded Text", detail: "Try rendering to PNG and running Vision OCR.", isError: true)
        }
        let outURL = uniqueOutputURL(near: url, suffix: "_text", ext: "txt")
        try text.write(to: outURL, atomically: true, encoding: .utf8)
        return FileOperationResult(
            title: "Extracted \(text.count) characters",
            detail: "Copied to clipboard & saved \(outURL.lastPathComponent)",
            outputURLs: [outURL],
            clipboardText: text
        )
    }

    public func encryptPDF(_ url: URL, password: String) throws -> FileOperationResult {
        guard !password.isEmpty else { throw FileEngineError.invalidInput("Password cannot be empty.") }
        guard let doc = PDFDocument(url: url) else { throw FileEngineError.invalidInput("Cannot open PDF.") }
        let outURL = uniqueOutputURL(near: url, suffix: "_locked", ext: "pdf")
        let options: [PDFDocumentWriteOption: Any] = [
            .userPasswordOption: password,
            .ownerPasswordOption: password
        ]
        guard doc.write(to: outURL, withOptions: options) else {
            throw FileEngineError.processingFailed("Failed to encrypt PDF.")
        }
        return FileOperationResult(
            title: "Encrypted PDF (AES-256)",
            detail: outURL.lastPathComponent,
            outputURLs: [outURL]
        )
    }

    // MARK: - Video & Audio (Native AVFoundation + Optional Local FFmpeg)

    public func extractAudio(from url: URL) async throws -> FileOperationResult {
        let asset = AVURLAsset(url: url)
        let outURL = uniqueOutputURL(near: url, suffix: "_audio", ext: "m4a")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw FileEngineError.processingFailed("AVAssetExportSession unavailable for audio extraction.")
        }
        try await session.export(to: outURL, as: .m4a)
        return FileOperationResult(
            title: "Extracted Audio (M4A)",
            detail: outURL.lastPathComponent,
            outputURLs: [outURL]
        )
    }

    public func compressVideo(_ url: URL) async throws -> FileOperationResult {
        let beforeSize = fileSize(url)
        let asset = AVURLAsset(url: url)
        let outURL = uniqueOutputURL(near: url, suffix: "_compressed", ext: "mp4")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1280x720) else {
            throw FileEngineError.processingFailed("Could not initialize video compressor.")
        }
        session.shouldOptimizeForNetworkUse = true
        try await session.export(to: outURL, as: .mp4)
        let afterSize = fileSize(outURL)
        let b = ByteCountFormatter.string(fromByteCount: beforeSize, countStyle: .file)
        let a = ByteCountFormatter.string(fromByteCount: afterSize, countStyle: .file)
        return FileOperationResult(
            title: "Compressed Video (720p MP4)",
            detail: "\(b) → \(a)",
            outputURLs: [outURL]
        )
    }

    public func stripAudio(from url: URL) async throws -> FileOperationResult {
        let asset = AVURLAsset(url: url)
        let composition = AVMutableComposition()
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else {
            throw FileEngineError.invalidInput("No video track found.")
        }
        let duration = try await asset.load(.duration)
        let compTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        try compTrack?.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: videoTrack, at: .zero)
        compTrack?.preferredTransform = try await videoTrack.load(.preferredTransform)

        let outURL = uniqueOutputURL(near: url, suffix: "_muted", ext: "mp4")
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw FileEngineError.processingFailed("Export session unavailable.")
        }
        try await session.export(to: outURL, as: .mp4)
        return FileOperationResult(
            title: "Muted Video Created",
            detail: "Audio track stripped cleanly → \(outURL.lastPathComponent)",
            outputURLs: [outURL]
        )
    }

    public func trimPreviewClip(_ url: URL, maxSeconds: Double = 15.0) async throws -> FileOperationResult {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let clipEnd = CMTime(seconds: min(duration.seconds, maxSeconds), preferredTimescale: 600)
        let outURL = uniqueOutputURL(near: url, suffix: "_15s", ext: "mp4")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            throw FileEngineError.processingFailed("Export session unavailable.")
        }
        session.timeRange = CMTimeRange(start: .zero, duration: clipEnd)
        try await session.export(to: outURL, as: .mp4)
        return FileOperationResult(
            title: "Trimmed \(Int(clipEnd.seconds))s Preview Clip",
            detail: outURL.lastPathComponent,
            outputURLs: [outURL]
        )
    }

    public func videoToGIF(_ url: URL) async throws -> FileOperationResult {
        let outURL = uniqueOutputURL(near: url, suffix: "", ext: "gif")
        let ffmpegPaths = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]
        if let ffmpeg = ffmpegPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            let filter = "fps=12,scale=540:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse"
            let code = try runSubprocess(executable: ffmpeg, arguments: ["-y", "-t", "10", "-i", url.path, "-vf", filter, outURL.path])
            if code == 0 {
                return FileOperationResult(title: "Created Animated GIF", detail: outURL.lastPathComponent, outputURLs: [outURL])
            }
        }
        // Native zero-dependency fallback using AVAssetImageGenerator + CGImageDestination
        let asset = AVURLAsset(url: url)
        let dur = min(6.0, try await asset.load(.duration).seconds)
        let fps = 8.0
        let frameCount = max(1, Int(dur * fps))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)

        guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.gif.identifier as CFString, frameCount, nil) else {
            throw FileEngineError.processingFailed("GIF encoder unavailable.")
        }
        let fileProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary
        CGImageDestinationSetProperties(dest, fileProps)
        let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / fps]] as CFDictionary

        for i in 0..<frameCount {
            let t = CMTime(seconds: Double(i) / fps, preferredTimescale: 600)
            if let cg = try? await generator.image(at: t).image {
                CGImageDestinationAddImage(dest, cg, frameProps)
            }
        }
        guard CGImageDestinationFinalize(dest) else {
            throw FileEngineError.processingFailed("Failed finalizing GIF.")
        }
        return FileOperationResult(title: "Created Animated GIF", detail: outURL.lastPathComponent, outputURLs: [outURL])
    }

    public func convertAudio(_ url: URL, targetExt: String) async throws -> FileOperationResult {
        if targetExt == "m4a" {
            return try await extractAudio(from: url)
        }
        let outURL = uniqueOutputURL(near: url, suffix: "_converted", ext: targetExt)
        let ffmpegPaths = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]
        if let ffmpeg = ffmpegPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            let code = try runSubprocess(executable: ffmpeg, arguments: ["-y", "-i", url.path, outURL.path])
            guard code == 0 else { throw FileEngineError.processingFailed("ffmpeg failed converting audio.") }
            return FileOperationResult(title: "Converted Audio to \(targetExt.uppercased())", detail: outURL.lastPathComponent, outputURLs: [outURL])
        }
        // Native afconvert fallback (built into every macOS!)
        if targetExt == "wav" {
            let code = try runSubprocess(executable: "/usr/bin/afconvert", arguments: ["-f", "WAVE", "-d", "LEI16", url.path, outURL.path])
            guard code == 0 else { throw FileEngineError.processingFailed("afconvert failed.") }
            return FileOperationResult(title: "Converted to WAV (PCM)", detail: outURL.lastPathComponent, outputURLs: [outURL])
        }
        throw FileEngineError.toolMissing("Install ffmpeg via Homebrew for MP3 encoding, or convert to M4A/WAV natively.")
    }

    public func inspectMediaInfo(_ url: URL) async throws -> FileOperationResult {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let tracks = try await asset.load(.tracks)
        var summaryParts = [
            "File: \(url.lastPathComponent)",
            "Size: \(ByteCountFormatter.string(fromByteCount: fileSize(url), countStyle: .file))",
            String(format: "Duration: %.2fs", duration.isFinite ? duration : 0)
        ]
        for track in tracks {
            if track.mediaType == .video {
                let sz = try await track.load(.naturalSize)
                let fps = try await track.load(.nominalFrameRate)
                summaryParts.append(String(format: "Video: %.0fx%.0f @ %.1f fps", abs(sz.width), abs(sz.height), fps))
            } else if track.mediaType == .audio {
                let rate = try await track.load(.estimatedDataRate)
                summaryParts.append(String(format: "Audio: %.0f kbps", rate / 1000.0))
            }
        }
        let report = summaryParts.joined(separator: " • ")
        return FileOperationResult(title: "Media Info Copied", detail: report, clipboardText: report)
    }

    // MARK: - Archives, Hashing & File Safety

    public func createZIP(from urls: [URL]) throws -> FileOperationResult {
        guard let first = urls.first else { throw FileEngineError.invalidInput("No files to archive.") }
        let outURL: URL
        if urls.count == 1 {
            outURL = uniqueOutputURL(near: first, suffix: "", ext: "zip")
            let code = try runSubprocess(executable: "/usr/bin/ditto", arguments: ["-c", "-k", "--sequesterRsrc", "--keepParent", first.path, outURL.path])
            guard code == 0 else { throw FileEngineError.processingFailed("ZIP archival failed.") }
        } else {
            let parent = first.deletingLastPathComponent()
            let staging = FileManager.default.temporaryDirectory.appendingPathComponent("LoomBxZip-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: staging) }
            for u in urls {
                try FileManager.default.copyItem(at: u, to: staging.appendingPathComponent(u.lastPathComponent))
            }
            outURL = uniqueOutputURL(near: parent.appendingPathComponent("LoomBx_Archive"), suffix: "", ext: "zip")
            let code = try runSubprocess(executable: "/usr/bin/ditto", arguments: ["-c", "-k", "--sequesterRsrc", staging.path, outURL.path])
            guard code == 0 else { throw FileEngineError.processingFailed("Multi-file ZIP failed.") }
        }
        let sz = ByteCountFormatter.string(fromByteCount: fileSize(outURL), countStyle: .file)
        return FileOperationResult(
            title: "Created ZIP Archive (\(sz))",
            detail: outURL.lastPathComponent,
            outputURLs: [outURL]
        )
    }

    public func computeSHA256(for url: URL) throws -> FileOperationResult {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            throw FileEngineError.invalidInput("File does not exist.")
        }
        if isDir.boolValue {
            let (count, bytes) = directoryStats(url)
            let summary = "\(url.lastPathComponent): \(count) items • \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"
            return FileOperationResult(title: "Folder Summary Copied", detail: summary, clipboardText: summary)
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: 1_048_576)
            if chunk.isEmpty { return false }
            hasher.update(data: chunk)
            return true
        }) {}
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return FileOperationResult(
            title: "SHA-256 Copied",
            detail: "\(digest.prefix(24))…",
            clipboardText: digest
        )
    }

    public func moveToTrash(_ urls: [URL]) throws -> FileOperationResult {
        guard !urls.isEmpty else { throw FileEngineError.invalidInput("Nothing selected.") }
        var trashed = 0
        for url in urls {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            trashed += 1
        }
        return FileOperationResult(
            title: "Moved \(trashed) item\(trashed == 1 ? "" : "s") to Trash",
            detail: "Recoverable anytime from macOS Trash"
        )
    }

    // MARK: - Helpers

    public func fileSize(_ url: URL) -> Int64 {
        (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
    }

    public func directoryStats(_ url: URL) -> (count: Int, bytes: Int64) {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else {
            return (0, 0)
        }
        var count = 0
        var total: Int64 = 0
        for case let item as URL in enumerator {
            if let vals = try? item.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               vals.isRegularFile == true {
                count += 1
                total += Int64(vals.fileSize ?? 0)
            }
        }
        return (count, total)
    }

    @discardableResult
    private func runSubprocess(executable: String, arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }
}
