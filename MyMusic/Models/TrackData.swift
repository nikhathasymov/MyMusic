import Foundation

// This struct acts as a temporary "bridge" between the file and the database
struct TrackData {
    let title: String
    let artist: String?
    let album: String?
    let fileName: String
    let duration: TimeInterval
    let artworkData: Data?
    let isVideo: Bool
}
