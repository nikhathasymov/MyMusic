import Foundation
import SwiftUI
import SwiftData
import PhotosUI

struct TrackEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var track: AudioTrack
    @State private var selectedItem: PhotosPickerItem?
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Artwork") {
                    HStack {
                        Spacer()
                        VStack {
                            if let data = track.artworkData, let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 150, height: 150).cornerRadius(10).clipped()
                            } else {
                                RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.2)).frame(width: 150, height: 150).overlay(Image(systemName: "photo"))
                            }
                            PhotosPicker(selection: $selectedItem, matching: .images) {
                                Text("Change Cover").padding(.top, 5)
                            }
                        }
                        Spacer()
                    }
                }
                Section("Details") {
                    TextField("Title", text: Binding(get: { track.userDisplayName ?? track.title }, set: { track.userDisplayName = $0 }))
                    // An empty field means no artist, so the list shows "Unknown Artist"
                    TextField("Artist", text: Binding(get: { track.artist ?? "" }, set: { track.artist = $0.isEmpty ? nil : $0 }))
                }
            }
            .navigationTitle("Edit Metadata")
            .toolbar { Button("Done") { dismiss() } }
            // So an edited title or artist also shows on the lock screen
            .onDisappear { AudioEngine.shared.updateLockScreen() }
            .onChange(of: track.userDisplayName) { save() }
            .onChange(of: track.artist) { save() }
            .onChange(of: selectedItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                        track.artworkData = data
                        save()
                        AudioEngine.shared.updateLockScreen()
                    }
                }
            }
        }
    }

    // SwiftData saves by itself, but only after a delay. Saving at once means an edit
    // is not lost if the app is stopped in the meantime.
    private func save() {
        do {
            try modelContext.save()
        } catch {
            print("Failed to save the edit: \(error)")
        }
    }
}
