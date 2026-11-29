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
    @Query private var tracks: [AudioTrack]
    @Bindable var viewModel: PlayerViewModel
    @Binding var selectedTrackForEditing: AudioTrack?
    private let searchText: String

    init(searchText: String, sortOrder: SortDescriptor<AudioTrack>, viewModel: PlayerViewModel, selectedTrackForEditing: Binding<AudioTrack?>) {
        self.searchText = searchText
        self.viewModel = viewModel
        self._selectedTrackForEditing = selectedTrackForEditing
        
        let predicate = #Predicate<AudioTrack> { track in
            if searchText.isEmpty {
                return true
            } else {
                return track.title.localizedStandardContains(searchText) ||
                       (track.artist?.localizedStandardContains(searchText) ?? false)
            }
        }
        
        _tracks = Query(filter: predicate, sort: [sortOrder])
    }

    var body: some View {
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
            .onDelete(perform: deleteTracks)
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

    private func deleteTracks(offsets: IndexSet) {
        // Pick out the tracks first: the list changes as soon as one is deleted
        let selected = offsets.map { tracks[$0] }
        for track in selected {
            LibraryManager.shared.delete(track, from: modelContext)
        }
    }
}
