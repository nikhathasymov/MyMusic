import SwiftUI

/// The tracks in the order they will play. Tap one to jump to it.
struct QueueView: View {
    @Environment(\.dismiss) private var dismiss
    let engine: AudioEngine

    var body: some View {
        NavigationStack {
            List(engine.queuedTracks) { track in
                Button {
                    engine.jump(to: track)
                    dismiss()
                } label: {
                    HStack {
                        TrackRowView(track: track)
                        Spacer()
                        if track == engine.currentTrack {
                            Image(systemName: "speaker.wave.2.fill").foregroundStyle(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
