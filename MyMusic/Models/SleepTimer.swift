/// When the app should stop playing by itself.
enum SleepTimer: Hashable {
    case off
    case minutes(Int)
    case endOfTrack
}
