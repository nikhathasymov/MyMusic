/// Why the app is asking the user for a folder name.
enum FolderPrompt {
    /// A new folder, optionally with a track to put straight into it
    case create(moving: AudioTrack?)
    case rename(Folder)
}
