import Foundation

/// Why a video could not be added to the Photos app.
enum PhotoSaveError: LocalizedError {
    case notAllowed
    case failed

    var errorDescription: String? {
        switch self {
        case .notAllowed: return "MyMusic isn't allowed to add to Photos. You can allow it in the Settings app, under MyMusic."
        case .failed: return "Photos couldn't save this video."
        }
    }
}
