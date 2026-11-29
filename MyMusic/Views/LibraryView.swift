import SwiftUI
import SwiftData

/// The root of the app: the library screens, plus the player and editor shown on top of them.
struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    // Shared by every screen, so a folder is sorted the same way as the main list
    @State private var sortOrder = LibrarySort.title
    @State private var selectedTrackForEditing: AudioTrack? = nil
    @State var viewModel = PlayerViewModel()

    var body: some View {
        NavigationStack {
            screen(for: nil)
                .navigationDestination(for: Folder.self) { folder in
                    screen(for: folder)
                }
        }
        .task { await LibraryManager.shared.repairVideos(in: modelContext) }
        .fullScreenCover(isPresented: $viewModel.showPlayer) {
            // The player is always dark, like a video player
            MusicPlayerView(viewModel: viewModel).preferredColorScheme(.dark)
        }
        .sheet(item: $selectedTrackForEditing) { track in TrackEditorView(track: track) }
    }

    private func screen(for folder: Folder?) -> some View {
        LibraryScreen(
            folder: folder,
            viewModel: viewModel,
            sortOrder: $sortOrder,
            selectedTrackForEditing: $selectedTrackForEditing
        )
    }
}
