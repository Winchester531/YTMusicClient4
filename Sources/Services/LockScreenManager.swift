import Foundation
import MediaPlayer
import UIKit

/// Manages lock-screen / Control Center / Now Playing info and remote commands
/// (play/pause, next, previous, seek) via MPNowPlayingInfoCenter and MPRemoteCommandCenter.
final class LockScreenManager {
    static let shared = LockScreenManager()

    private init() {
        setupRemoteCommands()
    }

    // MARK: - Now Playing info

    /// Update the Now Playing info shown on the lock screen and in Control Center.
    func updateNowPlaying(track: Track?, isPlaying: Bool, duration: Double, progress: Double) {
        var info: [String: Any] = [:]
        if let track = track {
            info[MPMediaItemPropertyTitle] = track.title
            info[MPMediaItemPropertyArtist] = track.artistNames
            info[MPMediaItemPropertyAlbumTitle] = track.album?.name ?? ""
            if let url = track.bestThumbnailURL {
                // Load the thumbnail asynchronously and set it as the artwork.
                Task { await setArtwork(url: url) }
            }
            info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
            info[MPNowPlayingInfoPropertyElapsedTime] = progress * duration
            info[MPNowPlayingInfoPropertyPlaybackDuration] = duration
        } else {
            info[MPNowPlayingInfoPropertyPlaybackRate] = 0.0
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func setArtwork(url: URL) async {
        guard let data = try? await URLSession.shared.data(from: url).0,
              let image = UIImage(data: data) else { return }
        let artwork = MPMediaItemArtwork(boundsSize: CGSize(width: 600, height: 600)) { _ in image }
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPMediaItemPropertyArtwork] = artwork
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Remote commands

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            PlayerManager.shared.togglePlayPause()
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            PlayerManager.shared.togglePlayPause()
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            PlayerManager.shared.togglePlayPause()
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            PlayerManager.shared.next()
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            PlayerManager.shared.previous()
            return .success
        }
        center.seekForwardCommand.addTarget { [weak self] event in
            let seconds = event.timeInterval
            let target = min(1.0, PlayerManager.shared.progress + seconds / max(1, PlayerManager.shared.duration))
            PlayerManager.shared.seek(to: target)
            return .success
        }
        center.seekBackwardCommand.addTarget { [weak self] event in
            let seconds = event.timeInterval
            let target = max(0.0, PlayerManager.shared.progress - seconds / max(1, PlayerManager.shared.duration))
            PlayerManager.shared.seek(to: target)
            return .success
        }
    }
}
