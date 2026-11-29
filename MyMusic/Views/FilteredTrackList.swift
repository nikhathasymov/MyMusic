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
    /// true while the user is ticking several items
    @Binding var isSelecting: Bool
    // The ticked tracks and folders
    @State private var selection: Set<PersistentIdentifier> = []
    @State private var confirmingDelete = false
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

    // Pinned folders first, then by name
    private var sortedFolders: [Folder] {
        allFolders.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private var selectedTracks: [AudioTrack] {
        allTracks.filter { selection.contains($0.persistentModelID) }
    }

    private var selectedFolders: [Folder] {
        allFolders.filter { selection.contains($0.persistentModelID) }
    }

    var body: some View {
        // What is on screen: filtered and sorted by the names the user sees
        let tracks = sortOrder.arrange(tracksInScope, matching: searchText)
        let folders = sortedFolders
        let showsFolders = folder == nil && searchText.isEmpty && !folders.isEmpty

        List(selection: $selection) {
            if showsFolders {
                Section("Folders") {
                    ForEach(folders, id: \.persistentModelID) { folder in
                        folderRow(folder)
                    }
                    .onDelete { offsets in
                        for folder in offsets.map({ folders[$0] }) { delete(folder) }
                    }
                    // While selecting, rows show tick circles instead of delete buttons
                    .deleteDisabled(isSelecting)
                }
            }
            if !tracks.isEmpty {
                Section {
                    ForEach(tracks, id: \.persistentModelID) { track in
                        trackRow(track, in: tracks)
                    }
                    .onDelete { offsets in delete(offsets, from: tracks) }
                    .deleteDisabled(isSelecting)
                } header: {
                    if showsFolders { Text("Songs") }
                }
            }
        }
        .environment(\.editMode, .constant(isSelecting ? .active : .inactive))
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                // Everything on screen, for Select All
                let visible = (showsFolders ? folders.map(\.persistentModelID) : []) + tracks.map(\.persistentModelID)
                selectionBar(visible: Set(visible))
            }
        }
        .onChange(of: isSelecting) { selection = [] }
        // So that nothing stays ticked while a search hides it
        .onChange(of: searchText) { selection = [] }
        .confirmationDialog("Delete the selected items?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete \(selection.count == 1 ? "1 Item" : "\(selection.count) Items")", role: .destructive) { deleteSelection() }
        } message: {
            Text("Songs and videos are removed from MyMusic and cannot be recovered. Deleting a folder keeps the songs inside it.")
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

    @ViewBuilder
    private func trackRow(_ track: AudioTrack, in tracks: [AudioTrack]) -> some View {
        let row = HStack {
            TrackRowView(track: track)
            Spacer()
            if track.isPinned { pinMark }
        }

        if isSelecting {
            // No tap or hold actions here, so that a tap ticks the row
            row
        } else {
            row
                // Make the whole row tappable, not only the picture and text
                .contentShape(Rectangle())
                .onTapGesture {
                    viewModel.engine.play(track: track, in: tracks)
                    viewModel.showPlayer = true
                }
                .contextMenu { menu(for: track) }
        }
    }

    private var pinMark: some View {
        Image(systemName: "pin.fill")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Pinned")
    }

    // The buttons shown at the bottom while selecting
    private func selectionBar(visible: Set<PersistentIdentifier>) -> some View {
        let tracks = selectedTracks
        let folders = selectedFolders
        // Unpin is offered only when everything ticked is already pinned
        let allPinned = !selection.isEmpty && tracks.allSatisfy(\.isPinned) && folders.allSatisfy(\.isPinned)

        return VStack(spacing: 12) {
            HStack {
                Text("\(selection.count) selected").font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Button("Select All") { selection = visible }
            }
            HStack {
                Button { setPinned(!allPinned, tracks: tracks, folders: folders) } label: {
                    Label(allPinned ? "Unpin" : "Pin", systemImage: allPinned ? "pin.slash" : "pin")
                }
                .disabled(selection.isEmpty)
                Spacer()
                Menu {
                    ForEach(sortedFolders) { target in
                        Button(target.name) { moveSelection(to: target) }
                    }
                    Button { createFolderForSelection() } label: { Label("New Folder…", systemImage: "folder.badge.plus") }
                    if tracks.contains(where: { $0.folder != nil }) {
                        Button { moveSelection(to: nil) } label: { Label("Remove from Folder", systemImage: "folder.badge.minus") }
                    }
                } label: {
                    Label("Move", systemImage: "folder")
                }
                // Folders cannot be moved into folders
                .disabled(tracks.isEmpty || !folders.isEmpty)
                Spacer()
                Button(role: .destructive) { confirmingDelete = true } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(selection.isEmpty)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }

    private func setPinned(_ pinned: Bool, tracks: [AudioTrack], folders: [Folder]) {
        for track in tracks { track.isPinned = pinned }
        for folder in folders { folder.isPinned = pinned }
        modelContext.saveNow()
        isSelecting = false
    }

    private func moveSelection(to target: Folder?) {
        for track in selectedTracks { track.folder = target }
        modelContext.saveNow()
        isSelecting = false
    }

    private func createFolderForSelection() {
        askForFolderName(.create(moving: selectedTracks))
        isSelecting = false
    }

    private func deleteSelection() {
        // Pick everything out first: the lists change as soon as something is deleted
        let tracks = selectedTracks
        let folders = selectedFolders
        isSelecting = false
        for track in tracks { LibraryManager.shared.delete(track, from: modelContext) }
        for folder in folders { delete(folder) }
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
                Spacer()
                if folder.isPinned { pinMark }
            }
        }
        .contextMenu {
            if !isSelecting {
                pinButton(isPinned: folder.isPinned) { folder.isPinned.toggle() }
                Button { askForFolderName(.rename(folder)) } label: { Label("Rename", systemImage: "pencil") }
                Button(role: .destructive) { delete(folder) } label: { Label("Delete Folder (Keeps Songs)", systemImage: "trash") }
            }
        }
    }

    private func pinButton(isPinned: Bool, toggle: @escaping () -> Void) -> some View {
        Button {
            toggle()
            modelContext.saveNow()
        } label: {
            Label(isPinned ? "Unpin" : "Pin", systemImage: isPinned ? "pin.slash" : "pin")
        }
    }

    // The options shown when a track is held down
    @ViewBuilder
    private func menu(for track: AudioTrack) -> some View {
        pinButton(isPinned: track.isPinned) { track.isPinned.toggle() }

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
            Button { askForFolderName(.create(moving: [track])) } label: { Label("New Folder…", systemImage: "folder.badge.plus") }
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
