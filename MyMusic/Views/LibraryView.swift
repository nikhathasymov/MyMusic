import Foundation
import SwiftUI
import SwiftData

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""
    @State private var sortOrder = SortDescriptor(\AudioTrack.title)
    @State private var showingFilePicker = false
    @State private var selectedTrackForEditing: AudioTrack? = nil
    @State private var failedImports: [String] = []
    @State var viewModel = PlayerViewModel()

    var body: some View {
        NavigationStack {
            // Pass the search and sort info to our subview
            FilteredTrackList(
                searchText: searchText,
                sortOrder: sortOrder,
                viewModel: viewModel,
                selectedTrackForEditing: $selectedTrackForEditing
            )
            // The mini player gets its own space, so it never hides the last track
            .safeAreaInset(edge: .bottom) {
                if let currentTrack = viewModel.engine.currentTrack {
                    miniPlayerView(track: currentTrack)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 10)
                }
            }
            .navigationTitle("MyMusic")
            .searchable(text: $searchText, prompt: "Search tracks or artists")
            .toolbar {
                // Sort Menu
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Sort By", selection: $sortOrder) {
                            Text("Title").tag(SortDescriptor(\AudioTrack.title))
                            Text("Artist").tag(SortDescriptor(\AudioTrack.artist))
                            Text("Date Added").tag(SortDescriptor(\AudioTrack.dateAdded, order: .reverse))
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingFilePicker = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [.audio, .movie], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    Task {
                        let imported = await LibraryManager.shared.importFiles(from: urls)
                        failedImports = imported.failedNames
                        for d in imported.tracks {
                            let newTrack = AudioTrack(title: d.title, artist: d.artist, album: d.album, fileName: d.fileName, duration: d.duration, artworkData: d.artworkData, isVideo: d.isVideo)
                            modelContext.insert(newTrack)
                        }
                    }
                }
            }
            .alert("Couldn't Import", isPresented: Binding(get: { !failedImports.isEmpty }, set: { if !$0 { failedImports = [] } })) {
                Button("OK") {}
            } message: {
                Text("These files could not be copied or played:\n" + failedImports.joined(separator: "\n"))
            }
            .task { await LibraryManager.shared.repairVideos(in: modelContext) }
            .fullScreenCover(isPresented: $viewModel.showPlayer) {
                // The player is always dark, like a video player
                MusicPlayerView(viewModel: viewModel).preferredColorScheme(.dark)
            }
            .sheet(item: $selectedTrackForEditing) { track in TrackEditorView(track: track) }
        }
    }

    @ViewBuilder
    private func miniPlayerView(track: AudioTrack) -> some View {
        HStack {
            if let data = track.artworkData, let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 45, height: 45).clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8).fill(.gray.opacity(0.2)).frame(width: 45, height: 45)
                    .overlay(Image(systemName: "music.note"))
            }
            VStack(alignment: .leading) {
                Text(track.displayName).font(.subheadline).bold().lineLimit(1)
                Text(track.artist ?? "Unknown").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(.leading, 8)
            Spacer()
            Button(action: { viewModel.engine.togglePlayback() }) {
                Image(systemName: viewModel.engine.isPlaying ? "pause.fill" : "play.fill").font(.title3).foregroundStyle(.primary)
            }
            .padding(.trailing, 10)
            Button(action: { viewModel.engine.nextTrack() }) {
                Image(systemName: "forward.fill").font(.title3).foregroundStyle(.primary)
            }
        }
        .padding(10)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 5, y: 2)
        .onTapGesture { viewModel.showPlayer = true }
    }
}	
