import SwiftUI

/// The small bar at the bottom of the library. Tap it to open the full player.
struct MiniPlayerView: View {
    @Bindable var viewModel: PlayerViewModel

    var body: some View {
        if let track = viewModel.engine.currentTrack {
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
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
    }
}
