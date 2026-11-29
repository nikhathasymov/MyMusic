/// What came out of an import: the files that worked, and the names of those that did not.
struct ImportResult {
    var tracks: [TrackData] = []
    var failedNames: [String] = []
}
