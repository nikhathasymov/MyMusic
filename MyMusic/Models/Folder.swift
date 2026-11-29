import Foundation
import SwiftData

/// A named group of tracks. It only records which tracks belong together; no files are moved.
@Model
final class Folder {
    var name: String
    // Pinned folders stay at the top. The default upgrades older libraries.
    var isPinned: Bool = false
    // Deleting a folder keeps its tracks: they just stop belonging to a folder
    @Relationship(deleteRule: .nullify, inverse: \AudioTrack.folder)
    var tracks: [AudioTrack] = []

    init(name: String) {
        self.name = name
    }
}
