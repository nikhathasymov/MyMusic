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
    /// Play videos as sound only
    var isAudioOnly = false
    private(set) var speed: Float = 1
    private(set) var sleepTimer: SleepTimer = .off
    /// The clock time a minutes timer stops playback, otherwise nil
    private(set) var sleepDeadline: Date?
    private var queue = PlayQueue<AudioTrack>()

    var currentTrack: AudioTrack? { queue.current }
    var queuedTracks: [AudioTrack] { queue.ordered }

    var isShuffle: Bool {
        get { queue.isShuffled }
        set { queue.setShuffle(newValue) }
    }

    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var unfinishedSeeks = 0
    @ObservationIgnored private var resumeAfterInterruption = false
    @ObservationIgnored private var sleepTask: Task<Void, Never>?

    // Observers are added here, once. The shared engine is never destroyed,
    // so they do not need to be removed.
    private init() {
        // Keep the sound of a video going when the app is in the background
        player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
        observePlayer()
        observeAudioSession()
        setUpRemoteCommands()
    }

    // MARK: - Controls

    func play(track: AudioTrack, in tracks: [AudioTrack]) {
        let isAlreadyLoaded = track == currentTrack
        // Next and previous follow the list the user chose from
        queue.start(with: track, in: tracks)
        // The same song carries on from where it is instead of starting again
        if isAlreadyLoaded { resume() } else { load(track) }
    }

    func togglePlayback() {
        if player.timeControlStatus == .paused { resume() } else { pause() }
    }

    func resume() {
        resumeAfterInterruption = false
        player.play()
    }

    func pause() {
        resumeAfterInterruption = false
        player.pause()
    }

    func seek(to time: TimeInterval) {
        // Show the new position straight away, and ignore the old one while the player jumps
        currentTime = time
        unfinishedSeeks += 1
        let cmTime = CMTime(seconds: time, preferredTimescale: 1000)
        player.seek(to: cmTime) { [weak self] _ in
            DispatchQueue.main.async {
                self?.unfinishedSeeks -= 1
                self?.updateLockScreenProgress()
            }
        }
    }

    func nextTrack() {
        if let track = queue.moveToNext(wrap: true) { load(track) }
    }

    func previousTrack() {
        if let track = queue.moveToPrevious() { load(track) }
    }

    func jump(to track: AudioTrack) {
        if track == currentTrack {
            resume()
        } else if let track = queue.jump(to: track) {
            load(track)
        }
    }

    /// Moves forward, or backward with a negative number.
    func skip(by seconds: TimeInterval) {
        guard let track = currentTrack else { return }
        // During a seek the player still reports the old position, so build on the new one
        let position = unfinishedSeeks > 0 ? currentTime : player.currentTime().seconds
        var target = max((position.isFinite ? position : 0) + seconds, 0)
        // Stop just short of the end, so the track finishes the normal way
        if track.duration > 0 { target = min(target, max(track.duration - 0.5, 0)) }
        seek(to: target)
    }

    func setSpeed(_ newSpeed: Float) {
        speed = newSpeed
        // The speed `play()` uses from now on
        player.defaultRate = newSpeed
        if player.timeControlStatus != .paused { player.rate = newSpeed }
    }

    func setSleepTimer(_ timer: SleepTimer) {
        sleepTask?.cancel()
        sleepTimer = timer
        sleepDeadline = nil
        guard case .minutes(let minutes) = timer else { return }

        let deadline = Date().addingTimeInterval(TimeInterval(minutes * 60))
        sleepDeadline = deadline
        sleepTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled, let self else { return }
            // If this runs very late, iOS had suspended the app because nothing was playing.
            // Pausing then would stop something the user has only just started again.
            if Date().timeIntervalSince(deadline) < 10 { self.pause() }
            self.setSleepTimer(.off)
        }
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
        if sleepTimer == .endOfTrack {
            setSleepTimer(.off)
            player.pause()
            seek(to: 0)
        } else if repeatMode == .one {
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
            DispatchQueue.main.async {
                self?.isPlaying = player.timeControlStatus != .paused
                self?.updateLockScreenProgress()
            }
        }

        // Jumps made anywhere (our time bar, the video view's controls)
        NotificationCenter.default.addObserver(forName: AVPlayerItem.timeJumpedNotification, object: nil, queue: .main) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            self.updateLockScreenProgress()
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
            // The speed may have changed, for example from the video view's speed menu
            self?.updateLockScreenProgress()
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

    // MARK: - Lock screen and Control Center

    /// Sends everything about the current track. Call it when the track or its details change.
    func updateLockScreen() {
        guard let track = currentTrack else { return }
        var info = [String: Any]()
        info[MPMediaItemPropertyTitle] = track.displayName
        info[MPMediaItemPropertyArtist] = track.artist ?? "Unknown Artist"
        if let album = track.album {
            info[MPMediaItemPropertyAlbumTitle] = album
        }
        // The progress bar needs a length. It is 0 if it could not be read at import.
        if track.duration.isFinite && track.duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = track.duration
        }
        if let data = track.artworkData, let image = UIImage(data: data) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        updateLockScreenProgress()
    }

    /// Sends the position and speed. iOS moves the progress bar by itself from these two,
    /// so this is only needed when playback starts, stops or jumps.
    private func updateLockScreenProgress() {
        let center = MPNowPlayingInfoCenter.default()
        guard var info = center.nowPlayingInfo else { return }
        // During a seek the player still reports the old position
        let position = unfinishedSeeks > 0 ? currentTime : player.currentTime().seconds
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = position.isFinite ? position : 0
        // A speed of 0 stops the bar while paused or loading
        info[MPNowPlayingInfoPropertyPlaybackRate] = player.timeControlStatus == .playing ? Double(player.rate) : 0
        info[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0
        center.nowPlayingInfo = info
    }

    /// Connects the lock screen, Control Center and headphone buttons to the player.
    private func setUpRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()
        handle(commands.playCommand) { engine, _ in engine.resume() }
        handle(commands.pauseCommand) { engine, _ in engine.pause() }
        handle(commands.togglePlayPauseCommand) { engine, _ in engine.togglePlayback() }
        handle(commands.nextTrackCommand) { engine, _ in engine.nextTrack() }
        handle(commands.previousTrackCommand) { engine, _ in engine.previousTrack() }
        // Dragging the progress bar
        handle(commands.changePlaybackPositionCommand) { engine, event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return }
            engine.seek(to: event.positionTime)
        }
    }

    private func handle(_ command: MPRemoteCommand, _ action: @escaping (AudioEngine, MPRemoteCommandEvent) -> Void) {
        command.addTarget { [weak self] event in
            guard let self, self.currentTrack != nil else { return .noActionableNowPlayingItem }
            action(self, event)
            return .success
        }
    }
}
