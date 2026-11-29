import Foundation
import SwiftUI

@Observable
class PlayerViewModel {
    var engine = AudioEngine.shared
    var showPlayer: Bool = false
    
    var progress: Double {
        get {
            guard let track = engine.currentTrack, track.duration > 0 else { return 0 }
            return engine.currentTime / track.duration
        }
        set {
            guard let track = engine.currentTrack else { return }
            engine.seek(to: newValue * track.duration)
        }
    }
    
    func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
