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
    @Query private var allFolders: [Folder]
    @Bindable var viewModel: PlayerViewModel
    @Binding var selectedTrackForEditing: AudioTrack?
    /// nil on the main screen
    let folder: Folder?
    let searchText: String
    let sortOrder: LibrarySort
    let isExtracting: Bool
    let isSavingToPhotos: Bool
    let askForFolderName: (FolderPrompt) -> Void
    let extractAudio: (AudioTrack) -> Void
    let saveToPhotos: (AudioTrack) -> Void

    // A folder shows its own tracks. The main screen shows tracks that are in no folder,
    // but searching there looks through everything.
    private var tracksInScope: [AudioTrack] {
        if let folder { return allTracks.filter { $0.folder == folder } }
        if searchText.isEmpty { return allTracks.filter { $0.folder == nil } }
        return allTracks
    }

    private var sortedFolders: [Folder] {
        allFolders.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        // What is on screen: filtered and sorted by the names the user sees
        let tracks = sortOrder.arrange(tracksInScope, matching: searchText)
        let folders = sortedFolders
        let showsFolders = folder == nil && searchText.isEmpty && !folders.isEmpty

        List {
            if showsFolders {
                Section("Folders") {
                    ForEach(folders) { folder in
                        folderRow(folder)
                    }
                    .onDelete { offsets in
                        for folder in offsets.map({ folders[$0] }) { delete(folder) }
                    }
                }
            }
            if !tracks.isEmpty {
                Section {
                    ForEach(tracks) { track in
                        TrackRowView(track: track)
                            // Make the whole row tappable, not only the picture and text
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.engine.play(track: track, in: tracks)
                                viewModel.showPlayer = true
                            }
                            .contextMenu { menu(for: track) }
                    }
                    .onDelete { offsets in delete(offsets, from: tracks) }
                } header: {
                    if showsFolders { Text("Songs") }
                }
            }
        }
        .overlay {
            if tracks.isEmpty && !showsFolders {
                if !searchText.isEmpty {
                    ContentUnavailableView.search
                } else if folder != nil {
                    ContentUnavailableView("Empty Folder", systemImage: "folder", description: Text("Tap + to import into this folder, or long-press a song and choose Move to Folder."))
                } else {
                    // Nothing has been imported yet
                    ContentUnavailableView("No Music Yet", systemImage: "music.note", description: Text("Tap + to import audio or video files."))
                }
            }
        }
    }

    private func folderRow(_ folder: Folder) -> some View {
        let count = allTracks.filter { $0.folder == folder }.count

        return NavigationLink(value: folder) {
            HStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(.gray.opacity(0.2))
                    .frame(width: 50, height: 50)
                    .overlay(Image(systemName: "folder.fill"))
                VStack(alignment: .leading) {
                    Text(folder.name).font(.headline)
                    Text(count == 1 ? "1 item" : "\(count) items")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .contextMenu {
            Button { askForFolderName(.rename(folder)) } label: { Label("Rename", systemImage: "pencil") }
            Button(role: .destructive) { delete(folder) } label: { Label("Delete Folder (Keeps Songs)", systemImage: "trash") }
        }
    }

    // The options shown when a track is held down
    @ViewBuilder
    private func menu(for track: AudioTrack) -> some View {
        Button { selectedTrackForEditing = track } label: { Label("Edit Info", systemImage: "pencil") }

        Menu {
            ForEach(sortedFolders) { folder in
                Button { move(track, to: folder) } label: {
                    if track.folder == folder {
                        Label(folder.name, systemImage: "checkmark")
                    } else {
                        Text(folder.name)
                    }
                }
            }
            Button { askForFolderName(.create(moving: track)) } label: { Label("New Folder…", systemImage: "folder.badge.plus") }
            if track.folder != nil {
                Button { move(track, to: nil) } label: { Label("Remove from Folder", systemImage: "folder.badge.minus") }
            }
        } label: {
            Label("Move to Folder", systemImage: "folder")
        }

        // Only for videos: a song has no sound to copy out, and Photos cannot hold songs
        if track.isVideo {
            Button { extractAudio(track) } label: { Label("Extract Audio (M4A Copy)", systemImage: "waveform") }
                .disabled(isExtracting)
            Button { saveToPhotos(track) } label: { Label("Save to Photos", systemImage: "square.and.arrow.down") }
                .disabled(isSavingToPhotos)
        }

        Button(role: .destructive) { LibraryManager.shared.delete(track, from: modelContext) } label: { Label("Delete", systemImage: "trash") }
    }

    private func move(_ track: AudioTrack, to folder: Folder?) {
        track.folder = folder
        modelContext.saveNow()
    }

    // The tracks are not deleted; they go back to the main screen
    private func delete(_ folder: Folder) {
        modelContext.delete(folder)
        modelContext.saveNow()
    }

    private func delete(_ offsets: IndexSet, from tracks: [AudioTrack]) {
        // Pick out the tracks first: the list changes as soon as one is deleted
        let selected = offsets.map { tracks[$0] }
        for track in selected {
            LibraryManager.shared.delete(track, from: modelContext)
        }
    }
}
