import AppKit
import Foundation
import LoomBxCore

/// Polls running Spotify or Apple Music locally without ever auto-launching closed players.
struct MediaControllerService: Sendable {
    func fetchNowPlaying() -> NowPlayingState {
        let runningIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))

        if runningIDs.contains("com.spotify.client"),
           let state = querySpotify() {
            return state
        }
        if runningIDs.contains("com.apple.Music"),
           let state = queryAppleMusic() {
            return state
        }
        return .idle
    }

    func playPause(preferred: MediaPlayerSource) {
        let target = resolveTarget(preferred)
        switch target {
        case .spotify: runAppleScript("tell application \"Spotify\" to playpause")
        case .appleMusic: runAppleScript("tell application \"Music\" to playpause")
        case .none: break
        }
    }

    func nextTrack(preferred: MediaPlayerSource) {
        let target = resolveTarget(preferred)
        switch target {
        case .spotify: runAppleScript("tell application \"Spotify\" to next track")
        case .appleMusic: runAppleScript("tell application \"Music\" to next track")
        case .none: break
        }
    }

    func previousTrack(preferred: MediaPlayerSource) {
        let target = resolveTarget(preferred)
        switch target {
        case .spotify: runAppleScript("tell application \"Spotify\" to previous track")
        case .appleMusic: runAppleScript("tell application \"Music\" to previous track")
        case .none: break
        }
    }

    private func resolveTarget(_ preferred: MediaPlayerSource) -> MediaPlayerSource {
        if preferred != .none { return preferred }
        let ids = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        if ids.contains("com.spotify.client") { return .spotify }
        if ids.contains("com.apple.Music") { return .appleMusic }
        return .none
    }

    private func querySpotify() -> NowPlayingState? {
        let src = """
        tell application "Spotify"
            if player state is stopped then return "STOPPED"
            set s to (player state as string)
            set t to name of current track
            set a to artist of current track
            set al to album of current track
            set p to player position
            set d to (duration of current track) / 1000
            return s & "|||" & t & "|||" & a & "|||" & al & "|||" & p & "|||" & d
        end tell
        """
        guard let raw = runAppleScript(src), raw != "STOPPED" else { return nil }
        return parse(raw, source: .spotify)
    }

    private func queryAppleMusic() -> NowPlayingState? {
        let src = """
        tell application "Music"
            if player state is stopped then return "STOPPED"
            set s to (player state as string)
            set t to name of current track
            set a to artist of current track
            set al to album of current track
            set p to player position
            set d to duration of current track
            return s & "|||" & t & "|||" & a & "|||" & al & "|||" & p & "|||" & d
        end tell
        """
        guard let raw = runAppleScript(src), raw != "STOPPED" else { return nil }
        return parse(raw, source: .appleMusic)
    }

    private func parse(_ raw: String, source: MediaPlayerSource) -> NowPlayingState? {
        let parts = raw.components(separatedBy: "|||")
        guard parts.count >= 6 else { return nil }
        let isPlaying = parts[0].lowercased().contains("playing")
        return NowPlayingState(
            player: source,
            isPlaying: isPlaying,
            title: parts[1].isEmpty ? "Untitled Track" : parts[1],
            artist: parts[2].isEmpty ? source.rawValue : parts[2],
            album: parts[3],
            positionSeconds: Double(parts[4]) ?? 0,
            durationSeconds: Double(parts[5]) ?? 0
        )
    }

    @discardableResult
    private func runAppleScript(_ source: String) -> String? {
        var err: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let descriptor = script.executeAndReturnError(&err)
        if err != nil { return nil }
        return descriptor.stringValue
    }
}
