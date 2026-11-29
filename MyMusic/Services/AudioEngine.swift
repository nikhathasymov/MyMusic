import Foundation
import AVFoundation
import MediaPlayer
import Observation

@Observable
class AudioEngine {
    static let shared = AudioEngine()

    // One player for the whole life of the app; we only swap the file it plays.
    // Not private, because the video view needs it.
    let player = AVPlayer()

    /// Mirrors the player. It is never set by hand, so it cannot drift out of step.
    private(set) var isPlaying = false
    private(set) var currentTime: TimeInterval = 0
    var repeatMode: RepeatMode = .off
    private var queue = PlayQueue<AudioTrack>()

    var currentTrack: AudioTrack? { queue.current }

    var isShuffle: Bool {
        get { queue.isShuffled }
        set { queue.setShuffle(newValue) }
    }

    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var unfinishedSeeks = 0
    @ObservationIgnored private var resumeAfterInterruption = false

    // Observers are added here, once. The shared engine is never destroyed,
    // so they do not need to be removed.
    private init() {
        observePlayer()
        observeAudioSession()
    }

    // MARK: - Controls

    func play(track: AudioTrack, in tracks: [AudioTrack]) {
        queue.start(with: track, in: tracks)
        load(track)
    }

    func togglePlayback() {
        resumeAfterInterruption = false
        if player.timeControlStatus == .paused { player.play() } else { player.pause() }
    }

    func seek(to time: TimeInterval) {
        // Show the new position straight away, and ignore the old one while the player jumps
        currentTime = time
        unfinishedSeeks += 1
        let cmTime = CMTime(seconds: time, preferredTimescale: 1000)
        player.seek(to: cmTime) { [weak self] _ in
            DispatchQueue.main.async { self?.unfinishedSeeks -= 1 }
        }
    }

    func nextTrack() {
        if let track = queue.moveToNext(wrap: true) { load(track) }
    }

    func previousTrack() {
        if let track = queue.moveToPrevious() { load(track) }
    }

    /// Call this before a track is deleted, so the player stops using it.
    func remove(_ track: AudioTrack) {
        let wasCurrent = track == currentTrack
        queue.remove(track)
        if wasCurrent { stop() }
    }

    // MARK: - Playback

    private func load(_ track: AudioTrack) {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(track.fileName)
        resumeAfterInterruption = false
        currentTime = 0
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.play()
        updateLockScreen()
    }

    private func stop() {
        resumeAfterInterruption = false
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentTime = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func handleTrackFinished() {
        if repeatMode == .one {
            seek(to: 0)
            player.play()
        } else if let track = queue.moveToNext(wrap: repeatMode == .all) {
            load(track)
        } else {
            // End of the list: stay on the last track, ready to play it again
            player.pause()
            seek(to: 0)
        }
    }

    // MARK: - Observers

    private func observePlayer() {
        // Fires for every change, including ones made by the video view's own controls
        statusObservation = player.observe(\.timeControlStatus) { [weak self] player, _ in
            DispatchQueue.main.async { self?.isPlaying = player.timeControlStatus != .paused }
        }

        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self, self.unfinishedSeeks == 0, time.seconds.isFinite else { return }
            self.currentTime = time.seconds
        }

        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            // Only react to the track that is loaded now
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            self.handleTrackFinished()
        }
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default

        // The player tells us when a call, alarm or Siri was what paused it
        center.addObserver(forName: AVPlayer.rateDidChangeNotification, object: player, queue: .main) { [weak self] note in
            let reason = note.userInfo?[AVPlayer.rateDidChangeReasonKey] as? AVPlayer.RateDidChangeReason
            if reason == .audioSessionInterrupted { self?.resumeAfterInterruption = true }
        }

        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            self?.handleInterruption(note)
        }

        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            self?.handleRouteChange(note)
        }
    }

    private func handleInterruption(_ note: Notification) {
        guard let value = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: value) else { return }

        switch type {
        case .began:
            if isPlaying { resumeAfterInterruption = true }
            player.pause()
        case .ended:
            // Resume only if we were playing before, and iOS says it is appropriate
            let optionsValue = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if resumeAfterInterruption && options.contains(.shouldResume) {
                try? AVAudioSession.sharedInstance().setActive(true)
                player.play()
            }
            resumeAfterInterruption = false
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ note: Notification) {
        guard let value = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: value) else { return }

        // Headphones unplugged or Bluetooth disconnected: don't carry on out loud
        if reason == .oldDeviceUnavailable {
            resumeAfterInterruption = false
            player.pause()
        }
    }

    // MARK: - Lock screen

    func updateLockScreen() {
        guard let track = currentTrack else { return }
        var info = [String: Any]()
        info[MPMediaItemPropertyTitle] = track.displayName
        info[MPMediaItemPropertyArtist] = track.artist ?? "Unknown Artist"
        if let data = track.artworkData, let image = UIImage(data: data) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
