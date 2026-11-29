//
//  FilteredTrackList.swift
//  MyMusic
//
//  Created by Nikhat on 5/10/26.
//

import SwiftUI
import SwiftData

struct FilteredTrackList: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allTracks: [AudioTrack]
    @Bindable var viewModel: PlayerViewModel
    @Binding var selectedTrackForEditing: AudioTrack?
    let searchText: String
    let sortOrder: LibrarySort

    var body: some View {
        // What is on screen: filtered and sorted by the names the user sees
        let tracks = sortOrder.arrange(allTracks, matching: searchText)

        List {
            ForEach(tracks) { track in
                TrackRowView(track: track)
                    // Make the whole row tappable, not only the picture and text
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewModel.engine.play(track: track, in: tracks)
                        viewModel.showPlayer = true
                    }
                    .contextMenu {
                        Button { selectedTrackForEditing = track } label: { Label("Edit Info", systemImage: "pencil") }
                        Button(role: .destructive) { LibraryManager.shared.delete(track, from: modelContext) } label: { Label("Delete", systemImage: "trash") }
                    }
            }
            .onDelete { offsets in delete(offsets, from: tracks) }
        }
        .overlay {
            if tracks.isEmpty {
                if searchText.isEmpty {
                    // Nothing has been imported yet
                    ContentUnavailableView("No Music Yet", systemImage: "music.note", description: Text("Tap + to import audio or video files."))
                } else {
                    ContentUnavailableView.search
                }
            }
        }
    }

    private func delete(_ offsets: IndexSet, from tracks: [AudioTrack]) {
        // Pick out the tracks first: the list changes as soon as one is deleted
        let selected = offsets.map { tracks[$0] }
        for track in selected {
            LibraryManager.shared.delete(track, from: modelContext)
        }
    }
}
