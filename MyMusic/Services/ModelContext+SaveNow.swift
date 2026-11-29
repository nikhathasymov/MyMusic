import SwiftData

extension ModelContext {
    /// Writes changes to storage at once. SwiftData also saves by itself, but only after a delay,
    /// so without this a change could be lost if the app were stopped right after it.
    func saveNow() {
        do {
            try save()
        } catch {
            print("Failed to save: \(error)")
        }
    }
}
