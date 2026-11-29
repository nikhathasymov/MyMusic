import Foundation

/// The ways the library can be sorted.
enum LibrarySort: Hashable {
    case title, artist, dateAdded

    /// The tracks that match the search: pinned ones first, then in this order.
    ///
    /// This is done here and not by the database, because the title on screen may be one the
    /// user typed. It is worked out in code (`displayName`), which SwiftData cannot search or sort.
    func arrange(_ tracks: [AudioTrack], matching search: String) -> [AudioTrack] {
        let matches = search.isEmpty ? tracks : tracks.filter { track in
            track.displayName.localizedStandardContains(search) ||
            (track.artist?.localizedStandardContains(search) ?? false)
        }
        return matches.sorted { first, second in
            if first.isPinned != second.isPinned { return first.isPinned }
            return comesBefore(first, second)
        }
    }

    private func comesBefore(_ first: AudioTrack, _ second: AudioTrack) -> Bool {
        switch self {
        case .title:
            return isBefore(first.displayName, second.displayName)
        case .artist:
            let firstArtist = first.artist ?? ""
            let secondArtist = second.artist ?? ""
            // Songs by the same artist are listed by title
            if firstArtist.localizedStandardCompare(secondArtist) == .orderedSame {
                return isBefore(first.displayName, second.displayName)
            }
            return isBefore(firstArtist, secondArtist)
        case .dateAdded:
            return first.dateAdded > second.dateAdded   // newest first
        }
    }

    // Compares the way the Files app does: ignores capitals and puts "2" before "10"
    private func isBefore(_ first: String, _ second: String) -> Bool {
        first.localizedStandardCompare(second) == .orderedAscending
    }
}
