import Foundation
import AVFoundation
import MediaPlayer
import Observation

@Observable
class AudioEngine {
    static let shared = AudioEngine()
    
    // We change this from 'private' to 'public' so our Video View can access it
    var player: AVPlayer?
    
    private var timeObserverToken: Any?
    // ... (rest of your variables stay the same)
    
    var isPlaying: Bool = false
    var currentTime: TimeInterval = 0
    var isShuffle: Bool = false
    var isRepeat: Bool = false
    var currentTrack: AudioTrack?
    var playlist: [AudioTrack] = []

    func play(track: AudioTrack, in queue: [AudioTrack]) {
        self.playlist = queue
        self.currentTrack = track
        
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(track.fileName)
        let playerItem = AVPlayerItem(url: url)
        
        removeTimeObserver()
        
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: playerItem, queue: .main) { _ in
            self.handleTrackFinished()
        }
        
        player = AVPlayer(playerItem: playerItem)
        addTimeObserver()
        player?.play()
        self.isPlaying = true
        updateLockScreen()
    }

    func togglePlayback() {
        if isPlaying { player?.pause() } else { player?.play() }
        isPlaying.toggle()
    }

    func seek(to time: TimeInterval) {
        let cmTime = CMTime(seconds: time, preferredTimescale: 1000)
        player?.seek(to: cmTime)
    }

    /// Call this before a track is deleted, so the player stops using it.
    func remove(_ track: AudioTrack) {
        playlist.removeAll { $0 == track }
        if currentTrack == track { stop() }
    }

    private func stop() {
        removeTimeObserver()
        player?.pause()
        player = nil
        currentTrack = nil
        isPlaying = false
        currentTime = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func addTimeObserver() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserverToken = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            self?.currentTime = time.seconds
        }
    }

    private func removeTimeObserver() {
        if let token = timeObserverToken {
            player?.removeTimeObserver(token)
            timeObserverToken = nil
        }
    }

    func nextTrack() {
        guard let current = currentTrack, !playlist.isEmpty else { return }
        let index = playlist.firstIndex(of: current) ?? 0
        let nextIndex = isShuffle ? Int.random(in: 0..<playlist.count) : (index + 1) % playlist.count
        play(track: playlist[nextIndex], in: playlist)
    }
    
    func previousTrack() {
        guard let current = currentTrack, !playlist.isEmpty else { return }
        let index = playlist.firstIndex(of: current) ?? 0
        let prevIndex = (index - 1 + playlist.count) % playlist.count
        play(track: playlist[prevIndex], in: playlist)
    }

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

    private func handleTrackFinished() {
        if isRepeat { player?.seek(to: .zero); player?.play() } else { nextTrack() }
    }
}
