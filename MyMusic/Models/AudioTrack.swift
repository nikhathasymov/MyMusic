import Foundation
import SwiftData

@Model
final class AudioTrack: Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var artist: String?
    var album: String?
    var fileName: String
    var duration: TimeInterval
    @Attribute(.externalStorage) var artworkData: Data?
    
    // User overrides
    var userDisplayName: String?
    var isVideo: Bool = false
    // The default value lets SwiftData upgrade a library saved before this field existed
    var dateAdded: Date = Date()
    // nil means the track is on the main screen. Optional, so older libraries upgrade by themselves.
    var folder: Folder?
    // Pinned tracks stay at the top of their list. The default upgrades older libraries.
    var isPinned: Bool = false

    var displayName: String {
        // If the user clears the title field, go back to the original title
        if let name = userDisplayName, !name.trimmingCharacters(in: .whitespaces).isEmpty {
            return name
        }
        return title
    }

    init(title: String, artist: String? = nil, album: String? = nil, fileName: String, duration: TimeInterval, artworkData: Data? = nil, isVideo: Bool = false) {
        self.title = title
        self.artist = artist
        self.album = album
        self.fileName = fileName
        self.duration = duration
        self.artworkData = artworkData
        self.isVideo = isVideo
        self.dateAdded = Date()
    }
    
    // Equatable conformance
    static func == (lhs: AudioTrack, rhs: AudioTrack) -> Bool {
        lhs.id == rhs.id
    }
}
