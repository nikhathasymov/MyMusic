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
    @State private var showingFilePicker = false
    @State private var failedImports: [String] = []
    @State private var folderPrompt: FolderPrompt?
    @State private var folderName = ""
    @State private var isExtracting = false
    @State private var extractionMessage: String?

    var body: some View {
        // Pass the search and sort info to our subview
        FilteredTrackList(
            viewModel: viewModel,
            selectedTrackForEditing: $selectedTrackForEditing,
            folder: folder,
            searchText: searchText,
            sortOrder: sortOrder,
            isExtracting: isExtracting,
            askForFolderName: ask,
            extractAudio: extractAudio
        )
        // The mini player gets its own space, so it never hides the last track
        .safeAreaInset(edge: .bottom) { MiniPlayerView(viewModel: viewModel) }
        .overlay {
            if isExtracting {
                ProgressView("Extracting audio…")
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .navigationTitle(folder?.name ?? "MyMusic")
        .searchable(text: $searchText, prompt: folder == nil ? "Search tracks or artists" : "Search this folder")
        .toolbar {
            ToolbarItem(placement: folder == nil ? .topBarLeading : .topBarTrailing) {
                sortMenu
            }
            // Folders cannot be put inside folders
            if folder == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { ask(.create(moving: nil)) } label: {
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
        case .create(let track):
            let newFolder = Folder(name: name)
            modelContext.insert(newFolder)
            track?.folder = newFolder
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
}
