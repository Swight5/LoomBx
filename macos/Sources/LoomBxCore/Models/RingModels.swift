import Foundation

public enum FileCategory: String, Sendable, CaseIterable, Codable {
    case image
    case pdf
    case video
    case audio
    case archive
    case appBundle
    case folder
    case document
    case generic
    case system

    public var displayName: String {
        switch self {
        case .image: "Image Loom"
        case .pdf: "PDF Loom"
        case .video: "Video Loom"
        case .audio: "Audio Loom"
        case .archive: "Archive Loom"
        case .appBundle: "App Inspector"
        case .folder: "Folder Loom"
        case .document: "Document Loom"
        case .generic: "File Loom"
        case .system: "System Ring"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .image: "photo.stack.fill"
        case .pdf: "doc.richtext.fill"
        case .video: "film.stack.fill"
        case .audio: "waveform.circle.fill"
        case .archive: "archivebox.fill"
        case .appBundle: "app.badge.checkmark.fill"
        case .folder: "folder.fill"
        case .document: "doc.text.fill"
        case .generic: "doc.fill"
        case .system: "sparkles"
        }
    }

    public static func categorize(url: URL) -> FileCategory {
        let ext = url.pathExtension.lowercased()
        if ext == "app" {
            return .appBundle
        }
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return .folder
        }
        switch ext {
        case "png", "jpg", "jpeg", "heic", "heif", "webp", "tiff", "tif", "gif", "bmp", "avif":
            return .image
        case "pdf":
            return .pdf
        case "mp4", "mov", "m4v", "mkv", "webm", "avi":
            return .video
        case "mp3", "m4a", "wav", "aac", "flac", "ogg", "aiff":
            return .audio
        case "zip", "tar", "gz", "tgz", "bz2", "xz", "7z", "rar", "dmg":
            return .archive
        case "txt", "md", "markdown", "rtf", "rtfd", "doc", "docx", "csv", "json", "xml", "yaml", "yml", "swift", "py", "ts", "js":
            return .document
        default:
            return .generic
        }
    }

    public static func categorize(urls: [URL]) -> FileCategory {
        guard !urls.isEmpty else { return .system }
        let categories = Set(urls.map { categorize(url: $0) })
        if categories.count == 1, let only = categories.first {
            return only
        }
        if categories.isSubset(of: [.image, .pdf]) {
            return .image
        }
        return .generic
    }
}

public enum RingActionKind: String, Sendable, Hashable, Codable {
    // Image actions
    case convertToPNG
    case convertToJPG
    case convertToWebP
    case compressImage
    case removeBackground
    case stripEXIF
    case ocrImage
    case resizeHalf
    case imagesToPDF

    // PDF actions
    case compressPDF
    case extractPDFText
    case mergePDFs
    case splitPDF
    case pdfToImages
    case encryptPDF

    // Video & Audio actions
    case compressVideo
    case extractAudio
    case videoToGIF
    case stripAudio
    case trimPreviewClip
    case audioToM4A
    case audioToWAV
    case audioToMP3
    case inspectMediaInfo

    // General / Folder / App actions
    case zipFiles
    case copySHA256
    case copyPath
    case shareFiles
    case pinToShelf
    case tidyFolder
    case inspectAppLeftovers
    case moveToTrash

    // System Quick-Ring actions
    case toggleKeepAwake
    case screenOCR
    case pickScreenColor
    case toggleAppearance
    case toggleFocusMode
    case openWindowSnapRing
    case toggleCameraMirror
    case openClipboardVault

    // Window Snap Sub-Ring actions
    case snapLeftHalf
    case snapRightHalf
    case snapTopHalf
    case snapBottomHalf
    case snapTopLeft
    case snapTopRight
    case snapCenter
    case snapMaximize
}

public struct RingAction: Identifiable, Sendable, Hashable {
    public let id: String
    public let kind: RingActionKind
    public let title: String
    public let subtitle: String
    public let sfSymbol: String
    public let accentHex: String
    public let destructive: Bool

    public init(
        kind: RingActionKind,
        title: String,
        subtitle: String,
        sfSymbol: String,
        accentHex: String,
        destructive: Bool = false
    ) {
        self.id = kind.rawValue
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.sfSymbol = sfSymbol
        self.accentHex = accentHex
        self.destructive = destructive
    }
}

public enum RingTheme: String, Sendable, CaseIterable, Identifiable, Codable {
    case liquidPrism = "Liquid Prism"
    case obsidianPro = "Obsidian Pro"
    case auroraMist = "Aurora Mist"
    case graphitePure = "Graphite Pure"

    public var id: String { rawValue }

    public var description: String {
        switch self {
        case .liquidPrism: "Iridescent frosted glass with prismatic specular edges"
        case .obsidianPro: "Deep stealth carbon glass with crisp sapphire glow"
        case .auroraMist: "Luminous cyan-violet atmospheric translucency"
        case .graphitePure: "Restrained Apple studio monochrome clarity"
        }
    }
}

public enum RingCatalog {
    public static func actions(for category: FileCategory, fileCount: Int) -> [RingAction] {
        switch category {
        case .image:
            return [
                RingAction(kind: .convertToPNG, title: "To PNG", subtitle: "Lossless PNG", sfSymbol: "photo.badge.arrow.down", accentHex: "#22D3EE"),
                RingAction(kind: .convertToJPG, title: "To JPEG", subtitle: "88% Quality", sfSymbol: "camera.aperture", accentHex: "#38BDF8"),
                RingAction(kind: .convertToWebP, title: "To WebP", subtitle: "Web Ready", sfSymbol: "globe", accentHex: "#6366F1"),
                RingAction(kind: .compressImage, title: "Compress", subtitle: "Shrink Size", sfSymbol: "arrow.down.right.and.arrow.up.left", accentHex: "#A855F7"),
                RingAction(kind: .removeBackground, title: "Cutout BG", subtitle: "On-Device AI", sfSymbol: "person.and.background.dotted", accentHex: "#EC4899"),
                RingAction(kind: .stripEXIF, title: "Scrub EXIF", subtitle: "Strip GPS", sfSymbol: "shield.lefthalf.filled", accentHex: "#F97316"),
                RingAction(kind: .ocrImage, title: "Copy Text", subtitle: "Vision OCR", sfSymbol: "text.viewfinder", accentHex: "#F59E0B"),
                fileCount > 1
                    ? RingAction(kind: .imagesToPDF, title: "Make PDF", subtitle: "Combine All", sfSymbol: "doc.richtext", accentHex: "#10B981")
                    : RingAction(kind: .resizeHalf, title: "Resize 50%", subtitle: "Half Scale", sfSymbol: "aspectratio", accentHex: "#10B981")
            ]

        case .pdf:
            return [
                RingAction(kind: .compressPDF, title: "Compress", subtitle: "Optimize PDF", sfSymbol: "arrow.down.doc.fill", accentHex: "#22D3EE"),
                RingAction(kind: .extractPDFText, title: "Copy Text", subtitle: "Extract All", sfSymbol: "doc.plaintext", accentHex: "#38BDF8"),
                RingAction(kind: .mergePDFs, title: "Merge PDFs", subtitle: "Single File", sfSymbol: "doc.on.doc.fill", accentHex: "#6366F1"),
                RingAction(kind: .splitPDF, title: "Split Pages", subtitle: "Per-Page PDF", sfSymbol: "rectangle.split.2x1", accentHex: "#A855F7"),
                RingAction(kind: .pdfToImages, title: "To PNGs", subtitle: "Render Pages", sfSymbol: "photo.on.rectangle.angled", accentHex: "#EC4899"),
                RingAction(kind: .encryptPDF, title: "Lock PDF", subtitle: "AES-256", sfSymbol: "lock.doc.fill", accentHex: "#F97316"),
                RingAction(kind: .copySHA256, title: "SHA-256", subtitle: "Copy Hash", sfSymbol: "number.circle", accentHex: "#F59E0B"),
                RingAction(kind: .pinToShelf, title: "Loom Shelf", subtitle: "Pin in Notch", sfSymbol: "tray.and.arrow.down.fill", accentHex: "#10B981")
            ]

        case .video:
            return [
                RingAction(kind: .compressVideo, title: "Compress", subtitle: "HEVC / H.264", sfSymbol: "film", accentHex: "#22D3EE"),
                RingAction(kind: .extractAudio, title: "Get Audio", subtitle: "M4A Track", sfSymbol: "waveform", accentHex: "#38BDF8"),
                RingAction(kind: .videoToGIF, title: "Make GIF", subtitle: "Loop Clip", sfSymbol: "sparkles.tv", accentHex: "#6366F1"),
                RingAction(kind: .stripAudio, title: "Mute Video", subtitle: "Drop Audio", sfSymbol: "speaker.slash.fill", accentHex: "#A855F7"),
                RingAction(kind: .trimPreviewClip, title: "15s Clip", subtitle: "Quick Trim", sfSymbol: "scissors", accentHex: "#EC4899"),
                RingAction(kind: .inspectMediaInfo, title: "Media Info", subtitle: "Codec & FPS", sfSymbol: "info.circle", accentHex: "#F97316"),
                RingAction(kind: .zipFiles, title: "Archive ZIP", subtitle: "Local Pack", sfSymbol: "archivebox", accentHex: "#F59E0B"),
                RingAction(kind: .pinToShelf, title: "Loom Shelf", subtitle: "Pin in Notch", sfSymbol: "tray.and.arrow.down.fill", accentHex: "#10B981")
            ]

        case .audio:
            return [
                RingAction(kind: .audioToM4A, title: "To M4A", subtitle: "AAC Audio", sfSymbol: "waveform.badge.plus", accentHex: "#22D3EE"),
                RingAction(kind: .audioToWAV, title: "To WAV", subtitle: "Lossless PCM", sfSymbol: "hifispeaker.fill", accentHex: "#38BDF8"),
                RingAction(kind: .audioToMP3, title: "To MP3", subtitle: "Universal", sfSymbol: "music.note", accentHex: "#6366F1"),
                RingAction(kind: .inspectMediaInfo, title: "Audio Info", subtitle: "Bitrate & Len", sfSymbol: "info.circle", accentHex: "#A855F7"),
                RingAction(kind: .zipFiles, title: "Archive ZIP", subtitle: "Compress", sfSymbol: "archivebox", accentHex: "#EC4899"),
                RingAction(kind: .copySHA256, title: "SHA-256", subtitle: "Copy Hash", sfSymbol: "number.circle", accentHex: "#F97316"),
                RingAction(kind: .shareFiles, title: "Share", subtitle: "AirDrop / OS", sfSymbol: "square.and.arrow.up", accentHex: "#F59E0B"),
                RingAction(kind: .pinToShelf, title: "Loom Shelf", subtitle: "Pin in Notch", sfSymbol: "tray.and.arrow.down.fill", accentHex: "#10B981")
            ]

        case .appBundle:
            return [
                RingAction(kind: .inspectAppLeftovers, title: "Deep Clean", subtitle: "Find Leftovers", sfSymbol: "sparkles.rectangle.stack", accentHex: "#EC4899"),
                RingAction(kind: .copySHA256, title: "Bundle Info", subtitle: "Check Hash", sfSymbol: "checkmark.shield.fill", accentHex: "#22D3EE"),
                RingAction(kind: .zipFiles, title: "Backup ZIP", subtitle: "Archive App", sfSymbol: "archivebox.fill", accentHex: "#6366F1"),
                RingAction(kind: .copyPath, title: "Copy Path", subtitle: "POSIX Path", sfSymbol: "link", accentHex: "#38BDF8"),
                RingAction(kind: .pinToShelf, title: "Loom Shelf", subtitle: "Pin in Notch", sfSymbol: "tray.and.arrow.down.fill", accentHex: "#10B981"),
                RingAction(kind: .shareFiles, title: "Share", subtitle: "macOS Share", sfSymbol: "square.and.arrow.up", accentHex: "#F59E0B"),
                RingAction(kind: .openClipboardVault, title: "Clipboard", subtitle: "Open Vault", sfSymbol: "doc.on.clipboard", accentHex: "#A855F7"),
                RingAction(kind: .moveToTrash, title: "Trash App", subtitle: "Safe Trash", sfSymbol: "trash.fill", accentHex: "#EF4444", destructive: true)
            ]

        case .folder:
            return [
                RingAction(kind: .tidyFolder, title: "Tidy Folder", subtitle: "Sort by Type", sfSymbol: "wand.and.stars", accentHex: "#22D3EE"),
                RingAction(kind: .zipFiles, title: "Archive ZIP", subtitle: "Pack Folder", sfSymbol: "archivebox.fill", accentHex: "#38BDF8"),
                RingAction(kind: .pinToShelf, title: "Loom Shelf", subtitle: "Pin in Notch", sfSymbol: "tray.and.arrow.down.fill", accentHex: "#6366F1"),
                RingAction(kind: .copyPath, title: "Copy Path", subtitle: "POSIX Path", sfSymbol: "link", accentHex: "#A855F7"),
                RingAction(kind: .shareFiles, title: "Share", subtitle: "AirDrop / OS", sfSymbol: "square.and.arrow.up", accentHex: "#EC4899"),
                RingAction(kind: .copySHA256, title: "Folder Info", subtitle: "Size & Count", sfSymbol: "chart.pie.fill", accentHex: "#F97316"),
                RingAction(kind: .openWindowSnapRing, title: "Snap Window", subtitle: "Layout Grid", sfSymbol: "rectangle.split.2x2", accentHex: "#F59E0B"),
                RingAction(kind: .moveToTrash, title: "Move Trash", subtitle: "Safe Trash", sfSymbol: "trash.fill", accentHex: "#EF4444", destructive: true)
            ]

        case .archive, .document, .generic:
            return [
                RingAction(kind: .zipFiles, title: "Archive ZIP", subtitle: "Local Pack", sfSymbol: "archivebox.fill", accentHex: "#22D3EE"),
                RingAction(kind: .copySHA256, title: "SHA-256", subtitle: "Verify Hash", sfSymbol: "checkmark.seal.fill", accentHex: "#38BDF8"),
                RingAction(kind: .pinToShelf, title: "Loom Shelf", subtitle: "Pin in Notch", sfSymbol: "tray.and.arrow.down.fill", accentHex: "#6366F1"),
                RingAction(kind: .copyPath, title: "Copy Path", subtitle: "POSIX Path", sfSymbol: "link", accentHex: "#A855F7"),
                RingAction(kind: .shareFiles, title: "Share", subtitle: "AirDrop / OS", sfSymbol: "square.and.arrow.up", accentHex: "#EC4899"),
                RingAction(kind: .openClipboardVault, title: "Clipboard", subtitle: "Open Vault", sfSymbol: "doc.on.clipboard", accentHex: "#F97316"),
                RingAction(kind: .openWindowSnapRing, title: "Snap Window", subtitle: "Layout Grid", sfSymbol: "rectangle.split.2x2", accentHex: "#F59E0B"),
                RingAction(kind: .moveToTrash, title: "Move Trash", subtitle: "Safe Trash", sfSymbol: "trash.fill", accentHex: "#EF4444", destructive: true)
            ]

        case .system:
            return [
                RingAction(kind: .toggleKeepAwake, title: "Keep Awake", subtitle: "Caffeinate", sfSymbol: "cup.and.saucer.fill", accentHex: "#22D3EE"),
                RingAction(kind: .screenOCR, title: "Screen OCR", subtitle: "Grab Text", sfSymbol: "text.viewfinder", accentHex: "#38BDF8"),
                RingAction(kind: .pickScreenColor, title: "Color Loupe", subtitle: "Pick HEX", sfSymbol: "eyedropper.halffull", accentHex: "#6366F1"),
                RingAction(kind: .toggleAppearance, title: "Dark / Light", subtitle: "Appearance", sfSymbol: "circle.lefthalf.filled", accentHex: "#A855F7"),
                RingAction(kind: .toggleFocusMode, title: "Focus Mode", subtitle: "25m Sprint", sfSymbol: "moon.stars.fill", accentHex: "#EC4899"),
                RingAction(kind: .openWindowSnapRing, title: "Window Snap", subtitle: "8-Way Grid", sfSymbol: "macwindow.on.rectangle", accentHex: "#F97316"),
                RingAction(kind: .toggleCameraMirror, title: "Cam Mirror", subtitle: "Quick Check", sfSymbol: "person.crop.circle.fill", accentHex: "#F59E0B"),
                RingAction(kind: .openClipboardVault, title: "Clipboard", subtitle: "Local Vault", sfSymbol: "doc.on.clipboard.fill", accentHex: "#10B981")
            ]
        }
    }

    public static var windowSnapActions: [RingAction] {
        [
            RingAction(kind: .snapTopHalf, title: "Top Half", subtitle: "Upper 50%", sfSymbol: "rectangle.tophalf.filled", accentHex: "#22D3EE"),
            RingAction(kind: .snapTopRight, title: "Top Right", subtitle: "NE Quarter", sfSymbol: "rectangle.inset.topright.filled", accentHex: "#38BDF8"),
            RingAction(kind: .snapRightHalf, title: "Right Half", subtitle: "Right 50%", sfSymbol: "rectangle.righthalf.filled", accentHex: "#6366F1"),
            RingAction(kind: .snapMaximize, title: "Maximize", subtitle: "Full Frame", sfSymbol: "arrow.up.left.and.arrow.down.right", accentHex: "#A855F7"),
            RingAction(kind: .snapBottomHalf, title: "Bottom Half", subtitle: "Lower 50%", sfSymbol: "rectangle.bottomhalf.filled", accentHex: "#EC4899"),
            RingAction(kind: .snapCenter, title: "Center 72%", subtitle: "Studio Focus", sfSymbol: "rectangle.center.inset.filled", accentHex: "#F97316"),
            RingAction(kind: .snapLeftHalf, title: "Left Half", subtitle: "Left 50%", sfSymbol: "rectangle.lefthalf.filled", accentHex: "#F59E0B"),
            RingAction(kind: .snapTopLeft, title: "Top Left", subtitle: "NW Quarter", sfSymbol: "rectangle.inset.topleft.filled", accentHex: "#10B981")
        ]
    }
}
