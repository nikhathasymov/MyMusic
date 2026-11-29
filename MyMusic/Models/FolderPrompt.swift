/// Why the app is asking the user for a folder name.
enum FolderPrompt {
    /// A new folder, with any tracks to put straight into it
    case create(moving: [AudioTrack])
    case rename(Folder)
}
