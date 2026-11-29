/// What happens when a track finishes.
enum RepeatMode {
    case off   // play to the end of the list, then stop
    case all   // start the list again after the last track
    case one   // play the same track again

    /// The mode the repeat button switches to: off, then all, then one.
    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }
}
