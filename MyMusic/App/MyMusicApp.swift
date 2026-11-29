import SwiftUI	
import SwiftData
import AVFoundation

@main
struct MyMusicApp: App {
    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, policy: .longFormAudio)
        try? session.setActive(true)
    }
    
    var body: some Scene {
        WindowGroup {
            LibraryView()
        }
        .modelContainer(for: [AudioTrack.self, Folder.self])
    }
}	
