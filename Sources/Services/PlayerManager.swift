import Foundation
import AVFoundation
import Combine

/// Manages playback of tracks (remote streams or local downloaded files) with a queue.
@MainActor
final class PlayerManager: ObservableObject {
    static let shared = PlayerManager()

    // MARK: - Published state

    @Published var currentTrack: Track?
    @Published var isPlaying: Bool = false
    @Published var progress: Double = 0           // 0...1
    @Published var duration: Double = 0
    @Published var queue: [Track] = []
    @Published var currentIndex: Int = -1
    @Published var errorMessage: String?

    // MARK: - Private state

    private var player: AVPlayer?
    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?
    private let downloadManager = DownloadManager.shared

    private init() {}

    // MARK: - Queue management

    /// Set the queue and start playing from `startIndex` (or 0).
    func setQueue(_ tracks: [Track], startAt index: Int = 0) {
        guard !tracks.isEmpty else { return }
        queue = tracks
        currentIndex = max(0, min(index, tracks.count - 1))
        playCurrent()
    }

    /// Play a single track (replaces the queue with just this track).
    func playTrack(_ track: Track) {
        setQueue([track], startAt: 0)
    }

    // MARK: - Transport controls

    func togglePlayPause() {
        guard let player = player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    func next() {
        guard currentIndex < queue.count - 1 else { return }
        currentIndex += 1
        playCurrent()
    }

    func previous() {
        // If we're more than 3 seconds in, restart the track; otherwise go to previous.
        if progress > 0.05 && duration > 0 {
            seek(to: 0)
            return
        }
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        playCurrent()
    }

    func seek(to fraction: Double) {
        let clamped = max(0, min(1, fraction))
        guard duration > 0 else { return }
        let time = CMTime(seconds: clamped * duration, preferredTimescale: 600)
        player?.seek(to: time)
        progress = clamped
    }

    // MARK: - Private playback logic

    private func playCurrent() {
        guard currentIndex >= 0 && currentIndex < queue.count else { return }
        let track = queue[currentIndex]
        currentTrack = track
        errorMessage = nil
        progress = 0
        duration = Double(track.durationSeconds ?? 0)

        Task { await loadAndPlay(track: track) }
    }

    private func loadAndPlay(track: Track) async {
        // Prefer local downloaded file if available (offline playback).
        if let localURL = downloadManager.localFileURL(for: track.videoId) {
            await startPlayer(url: localURL, isLocal: true)
            return
        }

        // Otherwise fetch a remote stream URL.
        do {
            let api = YTMusicAPI.shared
            guard let url = try await api.getStreamURL(videoId: track.videoId) else {
                errorMessage = "No audio stream available for this track."
                return
            }
            await startPlayer(url: url, isLocal: false)
        } catch let err as YTMusicError {
            errorMessage = err.errorDescription ?? "Playback failed"
        } catch {
            errorMessage = "Playback failed: \(error.localizedDescription)"
        }
    }

    private func startPlayer(url: URL, isLocal: Bool) async {
        // Stop any existing player and observer.
        if let token = timeObserverToken {
            player?.removeTimeObserver(token)
            timeObserverToken = nil
        }
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
            endObserver = nil
        }
        player?.pause()
        player = nil

        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)
        self.player = newPlayer

        // Observe end-of-track to auto-advance the queue.
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleTrackEnded() }
        }

        // Periodic time observer for progress updates.
        let token = newPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in self?.updateProgress(time: time) }
        }
        timeObserverToken = token

        // Read duration once the item is ready (poll briefly).
        Task { @MainActor [weak self] in
            var attempts = 0
            while attempts < 20 {
                let d = item.duration.seconds
                if d > 0 && !d.isNaN {
                    self?.duration = d
                    return
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
                attempts += 1
            }
        }

        newPlayer.play()
        isPlaying = true
    }

    private func updateProgress(time: CMTime) {
        guard player != nil, duration > 0 else { return }
        let current = time.seconds
        if current.isFinite && duration > 0 {
            progress = max(0, min(1, current / duration))
        }
    }

    private func handleTrackEnded() {
        // Auto-advance to next track in queue.
        if currentIndex < queue.count - 1 {
            next()
        } else {
            isPlaying = false
            progress = 0
        }
    }
}

