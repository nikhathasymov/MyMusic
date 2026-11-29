import SwiftUI
import SwiftData

/// One screen of the library: the main screen when `folder` is nil, otherwise that folder.
struct LibraryScreen: View {
    let folder: Folder?
    @Bindable var viewModel: PlayerViewModel
    @Binding var sortOrder: LibrarySort
    @Binding var selectedTrackForEditing: AudioTrack?

    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""
    @State private var isSelecting = false
    @State private var showingFilePicker = false
    @State private var failedImports: [String] = []
    @State private var folderPrompt: FolderPrompt?
    @State private var folderName = ""
    @State private var isExtracting = false
    @State private var extractionMessage: String?
    @State private var isSavingToPhotos = false
    @State private var savedToPhotos = false
    @State private var photoErrorMessage: String?

    var body: some View {
        // Pass the search and sort info to our subview
        FilteredTrackList(
            viewModel: viewModel,
            selectedTrackForEditing: $selectedTrackForEditing,
            isSelecting: $isSelecting,
            folder: folder,
            searchText: searchText,
            sortOrder: sortOrder,
            isExtracting: isExtracting,
            isSavingToPhotos: isSavingToPhotos,
            askForFolderName: ask,
            extractAudio: extractAudio,
            saveToPhotos: saveToPhotos
        )
        // The mini player gets its own space, so it never hides the last track.
        // While selecting, the selection buttons take its place.
        .safeAreaInset(edge: .bottom) {
            if !isSelecting { MiniPlayerView(viewModel: viewModel) }
        }
        .overlay {
            if let busyMessage {
                ProgressView(busyMessage)
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .navigationTitle(folder?.name ?? "MyMusic")
        .searchable(text: $searchText, prompt: folder == nil ? "Search tracks or artists" : "Search this folder")
        .toolbar {
            if isSelecting {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { isSelecting = false }
                }
            } else {
                ToolbarItem(placement: folder == nil ? .topBarLeading : .topBarTrailing) {
                    sortMenu
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Select") { isSelecting = true }
                }
                // Folders cannot be put inside folders
                if folder == nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { ask(.create(moving: [])) } label: {
                            Label("New Folder", systemImage: "folder.badge.plus")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingFilePicker = true } label: {
                        Label("Import", systemImage: "plus")
                    }
                }
            }
        }
        .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [.audio, .movie], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { importFiles(urls) }
        }
        .alert("Couldn't Import", isPresented: Binding(get: { !failedImports.isEmpty }, set: { if !$0 { failedImports = [] } })) {
            Button("OK") {}
        } message: {
            Text("These files could not be copied or played:\n" + failedImports.joined(separator: "\n"))
        }
        .alert("Couldn't Extract Audio", isPresented: Binding(get: { extractionMessage != nil }, set: { if !$0 { extractionMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(extractionMessage ?? "")
        }
        .alert("Saved to Photos", isPresented: $savedToPhotos) {
            Button("OK") {}
        } message: {
            Text("A copy of the video is now in the Photos app.")
        }
        .alert("Couldn't Save to Photos", isPresented: Binding(get: { photoErrorMessage != nil }, set: { if !$0 { photoErrorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(photoErrorMessage ?? "")
        }
        .alert(promptTitle, isPresented: Binding(get: { folderPrompt != nil }, set: { if !$0 { folderPrompt = nil } }), presenting: folderPrompt) { prompt in
            TextField("Folder name", text: $folderName)
            Button("Cancel", role: .cancel) {}
            Button("Save") { save(prompt) }
        }
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort By", selection: $sortOrder) {
                Text("Title").tag(LibrarySort.title)
                Text("Artist").tag(LibrarySort.artist)
                Text("Date Added").tag(LibrarySort.dateAdded)
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
        }
    }

    // What to show next to the spinner, or nil when nothing is being worked on
    private var busyMessage: String? {
        if isExtracting { return "Extracting audio…" }
        if isSavingToPhotos { return "Saving to Photos…" }
        return nil
    }

    private var promptTitle: String {
        if case .rename = folderPrompt { return "Rename Folder" }
        return "New Folder"
    }

    private func ask(_ prompt: FolderPrompt) {
        if case .rename(let folder) = prompt {
            folderName = folder.name
        } else {
            folderName = ""
        }
        folderPrompt = prompt
    }

    private func save(_ prompt: FolderPrompt) {
        let name = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }

        switch prompt {
        case .create(let tracks):
            let newFolder = Folder(name: name)
            modelContext.insert(newFolder)
            // A track may have been deleted while the name was being typed
            for track in tracks where !track.isDeleted { track.folder = newFolder }
        case .rename(let folder):
            folder.name = name
        }
        modelContext.saveNow()
    }

    private func importFiles(_ urls: [URL]) {
        Task {
            var failed: [String] = []
            // One file at a time, saving after each, so that stopping the app partway
            // keeps the files already imported
            for url in urls {
                let imported = await LibraryManager.shared.importFiles(from: [url])
                failed += imported.failedNames
                for d in imported.tracks {
                    let newTrack = AudioTrack(title: d.title, artist: d.artist, album: d.album, fileName: d.fileName, duration: d.duration, artworkData: d.artworkData, isVideo: d.isVideo)
                    modelContext.insert(newTrack)
                    // Files imported while inside a folder go into it, unless it was deleted meanwhile
                    if let folder, !folder.isDeleted, folder.modelContext != nil {
                        newTrack.folder = folder
                    }
                }
                modelContext.saveNow()
            }
            failedImports = failed
        }
    }

    private func extractAudio(_ video: AudioTrack) {
        isExtracting = true
        Task {
            do {
                try await LibraryManager.shared.addAudioCopy(of: video, to: modelContext)
            } catch {
                extractionMessage = error.localizedDescription
            }
            isExtracting = false
        }
    }

    private func saveToPhotos(_ video: AudioTrack) {
        // Read the file name now, while the track certainly still exists
        let fileName = video.fileName
        isSavingToPhotos = true
        Task {
            do {
                try await LibraryManager.shared.saveToPhotos(fileName: fileName)
                savedToPhotos = true
            } catch {
                photoErrorMessage = error.localizedDescription
            }
            isSavingToPhotos = false
        }
    }
}
