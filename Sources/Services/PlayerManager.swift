import Foundation
import AVFoundation
import Combine
import UIKit
import MediaPlayer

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
    private let localScanner = LocalLibraryScanner.shared
    private var backgroundObserver: NSObjectProtocol?

    private init() {
        configureAudioSession()
        observeAppLifecycle()
        _ = LockScreenManager.shared
    }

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
        LockScreenManager.shared.updateNowPlaying(track: currentTrack, isPlaying: !isPlaying, duration: duration, progress: progress)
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
        LockScreenManager.shared.updateNowPlaying(track: queue[currentIndex], isPlaying: false, duration: 0, progress: 0)
        guard currentIndex >= 0 && currentIndex < queue.count else { return }
        let track = queue[currentIndex]
        currentTrack = track
        errorMessage = nil
        progress = 0
        duration = Double(track.durationSeconds ?? 0)

        Task { await loadAndPlay(track: track) }
    }

    private func loadAndPlay(track: Track) async {
        // 1. Local file from a user-selected folder (scanned local tracks).
        if let localURL = localScanner.url(for: track.videoId) {
            await startPlayer(url: localURL, isLocal: true)
            return
        }
        // 2. Local downloaded file (offline playback).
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

    private var activeLocalScopeURL: URL?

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
        // Release the previous local file's security scope (if any) before starting a new one.
        if let prevURL = activeLocalScopeURL {
            prevURL.stopAccessingSecurityScopedResource()
            activeLocalScopeURL = nil
        }
        player?.pause()
        player = nil

        // Hold security scope for local files while the player reads them.
        if isLocal {
            _ = url.startAccessingSecurityScopedResource()
            activeLocalScopeURL = url
        }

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

        configureAudioSession()
        newPlayer.play()
        isPlaying = true
    }

    private func updateProgress(time: CMTime) {
        LockScreenManager.shared.updateNowPlaying(track: currentTrack, isPlaying: isPlaying, duration: duration, progress: progress)
        guard player != nil, duration > 0 else { return }
        let current = time.seconds
        if current.isFinite && duration > 0 {
            progress = max(0, min(1, current / duration))
        }
    }

    private func handleTrackEnded() {
        let settings = AppSettings.shared
        // Auto-advance to next track in queue (if enabled).
        if settings.autoplayEnabled && currentIndex < queue.count - 1 {
            next()
        } else {
            isPlaying = false
            progress = 0
        }
    }

    // MARK: - Audio session & background playback

    /// Configure the audio session for playback (background-capable). Safe to call repeatedly.
    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers, .allowAirPlay, .allowPictureInPicture]
            )
            // Activate the session so audio can play in background (when enabled) or foreground.
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { /* ignore */ }
    }

    /// Observe app lifecycle: pause when backgrounded if background playback is disabled.
    private func observeAppLifecycle() {
        let center = NotificationCenter.default
        // Remove any existing observer first (defensive).
        if let token = backgroundObserver { center.removeObserver(token) }
        backgroundObserver = center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleAppDidEnterBackground() }
        }
    }

    private func handleAppDidEnterBackground() {
        let settings = AppSettings.shared
        if !settings.backgroundPlaybackEnabled && isPlaying {
            player?.pause()
            isPlaying = false
        }
    }
}

