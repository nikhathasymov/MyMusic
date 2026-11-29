import Foundation

/// Why the sound could not be copied out of a video.
enum ExtractionError: LocalizedError {
    case noSound
    case failed

    var errorDescription: String? {
        switch self {
        case .noSound: return "This video has no sound."
        case .failed: return "The sound could not be saved."
        }
    }
}
