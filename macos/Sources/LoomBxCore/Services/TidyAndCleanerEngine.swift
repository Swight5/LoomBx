import Foundation

/// Vorssaint-inspired local Folder Tidy, Screenshot Cleaner, and Safe App Leftover Inspector.
public struct TidyAndCleanerEngine: Sendable {
    public init() {}

    public func bucketName(for url: URL) -> String? {
        let name = url.lastPathComponent
        if name.hasPrefix(".") { return nil }
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return nil
        }
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "heic", "webp", "gif", "svg", "tiff", "bmp", "psd", "raw":
            return "Images"
        case "pdf", "doc", "docx", "pages", "txt", "md", "rtf", "xls", "xlsx", "csv", "ppt", "pptx", "key", "numbers":
            return "Documents"
        case "mp4", "mov", "mkv", "webm", "avi", "m4v":
            return "Videos"
        case "mp3", "m4a", "wav", "flac", "aac", "ogg", "aiff":
            return "Audio"
        case "zip", "tar", "gz", "tgz", "7z", "rar", "bz2", "xz":
            return "Archives"
        case "dmg", "pkg", "iso", "appimage", "exe", "msi":
            return "Installers"
        case "swift", "py", "ts", "js", "rs", "go", "json", "yaml", "yml", "toml", "sh", "html", "css", "sql":
            return "Code"
        default:
            return "Other"
        }
    }

    public func planTidy(folder: URL) throws -> [TidyMove] {
        let fm = FileManager.default
        let items = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        var moves: [TidyMove] = []
        for item in items {
            guard let bucket = bucketName(for: item) else { continue }
            let destDir = folder.appendingPathComponent(bucket)
            let destFile = destDir.appendingPathComponent(item.lastPathComponent)
            if destFile.path != item.path {
                moves.append(TidyMove(sourcePath: item.path, destinationPath: destFile.path, folderBucket: bucket))
            }
        }
        return moves.sorted { $0.folderBucket < $1.folderBucket }
    }

    public func applyTidy(folder: URL, moves: [TidyMove]) throws -> Int {
        let fm = FileManager.default
        var completed: [TidyMove] = []
        for move in moves {
            let src = URL(fileURLWithPath: move.sourcePath)
            guard fm.fileExists(atPath: src.path) else { continue }
            var dst = URL(fileURLWithPath: move.destinationPath)
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: dst.path) {
                let stem = dst.deletingPathExtension().lastPathComponent
                let ext = dst.pathExtension
                let suffix = String(UUID().uuidString.prefix(4))
                let uniqueName = ext.isEmpty ? "\(stem)_\(suffix)" : "\(stem)_\(suffix).\(ext)"
                dst = dst.deletingLastPathComponent().appendingPathComponent(uniqueName)
            }
            try fm.moveItem(at: src, to: dst)
            completed.append(TidyMove(sourcePath: src.path, destinationPath: dst.path, folderBucket: move.folderBucket))
        }
        if !completed.isEmpty {
            let manifestURL = folder.appendingPathComponent(".loombx-tidy-undo.json")
            let data = try JSONEncoder().encode(completed)
            try data.write(to: manifestURL, options: .atomic)
        }
        return completed.count
    }

    public func undoLastTidy(folder: URL) throws -> Int {
        let fm = FileManager.default
        let manifestURL = folder.appendingPathComponent(".loombx-tidy-undo.json")
        guard fm.fileExists(atPath: manifestURL.path) else { return 0 }
        let data = try Data(contentsOf: manifestURL)
        let moves = try JSONDecoder().decode([TidyMove].self, from: data)
        var restored = 0
        for move in moves.reversed() {
            let current = URL(fileURLWithPath: move.destinationPath)
            let original = URL(fileURLWithPath: move.sourcePath)
            if fm.fileExists(atPath: current.path) && !fm.fileExists(atPath: original.path) {
                try fm.moveItem(at: current, to: original)
                restored += 1
            }
        }
        try? fm.removeItem(at: manifestURL)
        return restored
    }

    /// Scans Desktop & Downloads for old macOS screenshots (older than `olderThanDays`)
    public func findForgottenScreenshots(olderThanDays: Int = 7) -> [URL] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let dirs = [home.appendingPathComponent("Desktop"), home.appendingPathComponent("Downloads")]
        let cutoff = Date().addingTimeInterval(TimeInterval(-olderThanDays * 86_400))
        var results: [URL] = []

        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey, .isRegularFileKey], options: [.skipsHiddenFiles]) else { continue }
            for url in items {
                let lower = url.lastPathComponent.lowercased()
                let isImg = ["png", "jpg", "jpeg", "heic"].contains(url.pathExtension.lowercased())
                let looksLikeScreenshot = lower.contains("screenshot") || lower.contains("screen shot") || lower.hasPrefix("cleanShot".lowercased())
                guard isImg && looksLikeScreenshot else { continue }
                let created = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
                if created <= cutoff {
                    results.append(url)
                }
            }
        }
        return results.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Safe read-only leftover scanner for any `.app` bundle (moves nothing until user approves)
    public func scanAppLeftovers(appURL: URL) -> AppLeftoverReport {
        let fm = FileManager.default
        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        var bundleID = ""
        var appName = appURL.deletingPathExtension().lastPathComponent
        if let dict = NSDictionary(contentsOf: plistURL) {
            if let bid = dict["CFBundleIdentifier"] as? String { bundleID = bid }
            if let name = (dict["CFBundleDisplayName"] as? String) ?? (dict["CFBundleName"] as? String), !name.isEmpty {
                appName = name
            }
        }

        let library = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library")
        let searchRoots: [(String, URL)] = [
            ("Application Support", library.appendingPathComponent("Application Support")),
            ("Caches", library.appendingPathComponent("Caches")),
            ("Preferences", library.appendingPathComponent("Preferences")),
            ("Saved State", library.appendingPathComponent("Saved Application State")),
            ("Logs", library.appendingPathComponent("Logs")),
            ("Containers", library.appendingPathComponent("Containers")),
            ("HTTP Storages", library.appendingPathComponent("HTTPStorages")),
            ("WebKit", library.appendingPathComponent("WebKit"))
        ]

        let normalizedApp = appName.lowercased().replacingOccurrences(of: " ", with: "")
        let normalizedBundle = bundleID.lowercased()
        let fileEngine = FileEngine()

        var items: [AppLeftoverItem] = []
        // Include app bundle itself first
        let (_, appBytes) = fileEngine.directoryStats(appURL)
        items.append(AppLeftoverItem(url: appURL, kind: "Application Bundle", sizeBytes: appBytes, selected: false))

        for (kind, root) in searchRoots {
            guard let children = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: [.skipsHiddenFiles]) else { continue }
            for child in children {
                let lname = child.lastPathComponent.lowercased()
                let compact = lname.replacingOccurrences(of: " ", with: "")
                let matchesBundle = !normalizedBundle.isEmpty && (lname == normalizedBundle || lname.hasPrefix(normalizedBundle + ".") || lname.contains(normalizedBundle))
                let matchesName = normalizedApp.count >= 4 && (compact == normalizedApp || compact.hasPrefix(normalizedApp + "."))
                if matchesBundle || matchesName {
                    var isDir: ObjCBool = false
                    fm.fileExists(atPath: child.path, isDirectory: &isDir)
                    let bytes: Int64 = isDir.boolValue ? fileEngine.directoryStats(child).bytes : fileEngine.fileSize(child)
                    items.append(AppLeftoverItem(url: child, kind: kind, sizeBytes: bytes, selected: true))
                }
            }
        }

        return AppLeftoverReport(
            appName: appName,
            bundleIdentifier: bundleID.isEmpty ? "Unknown" : bundleID,
            appURL: appURL,
            items: items
        )
    }
}
