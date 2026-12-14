import Foundation

public enum LoomModule: String, Sendable, CaseIterable, Identifiable, Codable {
    case radialRing
    case notchIsland
    case clipboardVault
    case systemMonitor
    case windowManager
    case audioMixer
    case powerFocus
    case tidyCleaner

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .radialRing: "Loom Radial Ring"
        case .notchIsland: "Dynamic Notch Island"
        case .clipboardVault: "Clipboard Vault"
        case .systemMonitor: "System Telemetry"
        case .windowManager: "Window Snap Studio"
        case .audioMixer: "Audio & Media Hub"
        case .powerFocus: "Keep Awake & Focus"
        case .tidyCleaner: "Tidy & App Cleaner"
        }
    }

    public var subtitle: String {
        switch self {
        case .radialRing: "Context-aware cursor radial menu & local file processor"
        case .notchIsland: "Interactive notch surface, media deck, live HUD & file shelf"
        case .clipboardVault: "Private local clipboard history with color & snippet detection"
        case .systemMonitor: "Real-time CPU, memory, thermal, battery & network graphs"
        case .windowManager: "Precision screen-grid snapping via native Accessibility"
        case .audioMixer: "CoreAudio output/input routing, master volume & mic mute"
        case .powerFocus: "Native IOKit sleep prevention & Pomodoro focus sprints"
        case .tidyCleaner: "Undoable folder sorting, screenshot cleanup & leftover scanner"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .radialRing: "circle.hexagongrid.fill"
        case .notchIsland: "capsule.tophalf.filled"
        case .clipboardVault: "doc.on.clipboard.fill"
        case .systemMonitor: "gauge.with.dots.needle.67percent"
        case .windowManager: "macwindow.on.rectangle"
        case .audioMixer: "slider.vertical.3"
        case .powerFocus: "bolt.shield.fill"
        case .tidyCleaner: "wand.and.stars"
        }
    }

    public var accentHex: String {
        switch self {
        case .radialRing: "#22D3EE"
        case .notchIsland: "#6366F1"
        case .clipboardVault: "#10B981"
        case .systemMonitor: "#38BDF8"
        case .windowManager: "#F97316"
        case .audioMixer: "#EC4899"
        case .powerFocus: "#F59E0B"
        case .tidyCleaner: "#A855F7"
        }
    }
}

public struct SystemSnapshot: Sendable, Equatable {
    public var cpuPercent: Double
    public var memoryUsedGB: Double
    public var memoryTotalGB: Double
    public var diskFreeGB: Double
    public var diskTotalGB: Double
    public var networkDownKBps: Double
    public var networkUpKBps: Double
    public var batteryPercent: Int?
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var thermalLabel: String
    public var uptimeFormatted: String
    public var chipName: String

    public var memoryPercent: Double {
        guard memoryTotalGB > 0 else { return 0 }
        return min(100, max(0, (memoryUsedGB / memoryTotalGB) * 100.0))
    }

    public var diskUsedPercent: Double {
        guard diskTotalGB > 0 else { return 0 }
        return min(100, max(0, ((diskTotalGB - diskFreeGB) / diskTotalGB) * 100.0))
    }

    public static let placeholder = SystemSnapshot(
        cpuPercent: 0,
        memoryUsedGB: 0,
        memoryTotalGB: 16,
        diskFreeGB: 0,
        diskTotalGB: 512,
        networkDownKBps: 0,
        networkUpKBps: 0,
        batteryPercent: nil,
        isCharging: false,
        isPluggedIn: true,
        thermalLabel: "Nominal",
        uptimeFormatted: "0h 0m",
        chipName: "Apple Silicon"
    )

    public init(
        cpuPercent: Double,
        memoryUsedGB: Double,
        memoryTotalGB: Double,
        diskFreeGB: Double,
        diskTotalGB: Double,
        networkDownKBps: Double,
        networkUpKBps: Double,
        batteryPercent: Int?,
        isCharging: Bool,
        isPluggedIn: Bool,
        thermalLabel: String,
        uptimeFormatted: String,
        chipName: String
    ) {
        self.cpuPercent = cpuPercent
        self.memoryUsedGB = memoryUsedGB
        self.memoryTotalGB = memoryTotalGB
        self.diskFreeGB = diskFreeGB
        self.diskTotalGB = diskTotalGB
        self.networkDownKBps = networkDownKBps
        self.networkUpKBps = networkUpKBps
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.thermalLabel = thermalLabel
        self.uptimeFormatted = uptimeFormatted
        self.chipName = chipName
    }
}

public enum ClipboardItemKind: String, Sendable, Codable {
    case text
    case url
    case colorHex
    case code
}

public struct ClipboardEntry: Identifiable, Sendable, Equatable, Codable {
    public let id: UUID
    public let kind: ClipboardItemKind
    public let content: String
    public let preview: String
    public let hexColor: String?
    public let sourceApp: String
    public let timestamp: Date
    public var isPinned: Bool

    public init(
        id: UUID = UUID(),
        kind: ClipboardItemKind,
        content: String,
        preview: String,
        hexColor: String? = nil,
        sourceApp: String = "macOS",
        timestamp: Date = Date(),
        isPinned: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.content = content
        self.preview = preview
        self.hexColor = hexColor
        self.sourceApp = sourceApp
        self.timestamp = timestamp
        self.isPinned = isPinned
    }
}

public struct ShelfItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let url: URL
    public let name: String
    public let sizeBytes: Int64
    public let category: FileCategory
    public let addedAt: Date

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    public init(url: URL, addedAt: Date = Date()) {
        self.id = UUID()
        self.url = url
        self.name = url.lastPathComponent
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        self.sizeBytes = Int64(values?.fileSize ?? 0)
        self.category = FileCategory.categorize(url: url)
        self.addedAt = addedAt
    }
}

public enum MediaPlayerSource: String, Sendable, Equatable {
    case none = "Idle"
    case appleMusic = "Apple Music"
    case spotify = "Spotify"
}

public struct NowPlayingState: Sendable, Equatable {
    public var player: MediaPlayerSource
    public var isPlaying: Bool
    public var title: String
    public var artist: String
    public var album: String
    public var positionSeconds: Double
    public var durationSeconds: Double

    public var progress: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(1, max(0, positionSeconds / durationSeconds))
    }

    public static let idle = NowPlayingState(
        player: .none,
        isPlaying: false,
        title: "No Media Playing",
        artist: "Apple Music or Spotify",
        album: "",
        positionSeconds: 0,
        durationSeconds: 0
    )

    public init(
        player: MediaPlayerSource,
        isPlaying: Bool,
        title: String,
        artist: String,
        album: String,
        positionSeconds: Double,
        durationSeconds: Double
    ) {
        self.player = player
        self.isPlaying = isPlaying
        self.title = title
        self.artist = artist
        self.album = album
        self.positionSeconds = positionSeconds
        self.durationSeconds = durationSeconds
    }
}

public struct AudioDeviceInfo: Identifiable, Sendable, Equatable {
    public let id: UInt32
    public let name: String
    public let isOutput: Bool
    public let isDefault: Bool
    public let sampleRate: Double

    public init(id: UInt32, name: String, isOutput: Bool, isDefault: Bool, sampleRate: Double) {
        self.id = id
        self.name = name
        self.isOutput = isOutput
        self.isDefault = isDefault
        self.sampleRate = sampleRate
    }
}

public struct TidyMove: Identifiable, Sendable, Equatable, Codable {
    public let id: UUID
    public let sourcePath: String
    public let destinationPath: String
    public let folderBucket: String

    public init(id: UUID = UUID(), sourcePath: String, destinationPath: String, folderBucket: String) {
        self.id = id
        self.sourcePath = sourcePath
        self.destinationPath = destinationPath
        self.folderBucket = folderBucket
    }
}

public struct AppLeftoverItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let url: URL
    public let kind: String
    public let sizeBytes: Int64
    public var selected: Bool

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    public init(url: URL, kind: String, sizeBytes: Int64, selected: Bool = true) {
        self.id = UUID()
        self.url = url
        self.kind = kind
        self.sizeBytes = sizeBytes
        self.selected = selected
    }
}

public struct AppLeftoverReport: Sendable, Equatable {
    public let appName: String
    public let bundleIdentifier: String
    public let appURL: URL
    public var items: [AppLeftoverItem]

    public var totalBytes: Int64 {
        items.reduce(0) { $0 + $1.sizeBytes }
    }

    public init(appName: String, bundleIdentifier: String, appURL: URL, items: [AppLeftoverItem]) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.appURL = appURL
        self.items = items
    }
}

public struct FileOperationResult: Sendable, Equatable {
    public let title: String
    public let detail: String
    public let outputURLs: [URL]
    public let clipboardText: String?
    public let isError: Bool

    public init(
        title: String,
        detail: String,
        outputURLs: [URL] = [],
        clipboardText: String? = nil,
        isError: Bool = false
    ) {
        self.title = title
        self.detail = detail
        self.outputURLs = outputURLs
        self.clipboardText = clipboardText
        self.isError = isError
    }
}

public struct ColorSwatch: Identifiable, Sendable, Equatable, Codable {
    public let id: UUID
    public let hex: String
    public let rgb: String
    public let swiftCode: String
    public let timestamp: Date

    public init(id: UUID = UUID(), hex: String, rgb: String, swiftCode: String, timestamp: Date = Date()) {
        self.id = id
        self.hex = hex
        self.rgb = rgb
        self.swiftCode = swiftCode
        self.timestamp = timestamp
    }
}
