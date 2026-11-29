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

    init(searchText: String, sortOrder: SortDescriptor<AudioTrack>, viewModel: PlayerViewModel, selectedTrackForEditing: Binding<AudioTrack?>) {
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
                    .onTapGesture {
                        viewModel.engine.play(track: track, in: tracks)
                        viewModel.showPlayer = true
                    }
                    .contextMenu {
                        Button { selectedTrackForEditing = track } label: { Label("Edit Info", systemImage: "pencil") }
                        Button(role: .destructive) { modelContext.delete(track) } label: { Label("Delete", systemImage: "trash") }
                    }
            }
            .onDelete(perform: deleteTracks)
        }
        .overlay {
            if tracks.isEmpty {
                ContentUnavailableView.search
            }
        }
    }

    private func deleteTracks(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(tracks[index])
        }
    }
}
