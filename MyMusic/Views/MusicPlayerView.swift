 import Foundation
import SwiftUI
import AVKit // Added for video support

struct MusicPlayerView: View {
    @Bindable var viewModel: PlayerViewModel
    @Environment(\.dismiss) private var dismiss
    // Where the thumb is while a finger is on the time bar; nil otherwise
    @State private var dragTime: TimeInterval?

    var body: some View {
        VStack {
            Capsule()
                .fill(Color.secondary.opacity(0.5))
                .frame(width: 40, height: 5)
                .padding(.top, 10)

            if let track = viewModel.engine.currentTrack {
                Spacer()
                
                // --- NEW VIDEO LOGIC ---
                if track.isVideo || track.fileName.lowercased().hasSuffix(".mp4") || track.fileName.lowercased().hasSuffix(".mov") {
                    VideoPlayer(player: viewModel.engine.player)
                        .frame(height: 300)
                        .cornerRadius(15)
                        .padding(.horizontal)
                        .shadow(radius: 10)
                } else {
                    // Show Artwork if it's just audio
                    if let data = track.artworkData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 320, height: 320)
                            .cornerRadius(15)
                            .shadow(radius: 10)
                    } else {
                        RoundedRectangle(cornerRadius: 15)
                            .fill(Color.secondary.opacity(0.2))
                            .frame(width: 320, height: 320)
                            .overlay(Image(systemName: "music.note").font(.system(size: 100)).foregroundColor(.secondary))
                            .shadow(radius: 10)
                    }
                }
                // -----------------------

                Spacer()

                VStack(alignment: .leading) {
                    Text(track.displayName).font(.title2).bold().lineLimit(1)
                    Text(track.artist ?? "Unknown Artist").font(.title3).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 30)

                VStack(spacing: 5) {
                    Slider(value: Binding(
                        get: { dragTime ?? viewModel.engine.currentTime },
                        set: { newTime in
                            if dragTime == nil {
                                viewModel.engine.seek(to: newTime)
                            } else {
                                dragTime = newTime
                            }
                        }
                    ), in: 0...max(track.duration, 1), onEditingChanged: { isDragging in
                        if isDragging {
                            dragTime = viewModel.engine.currentTime
                        } else if let time = dragTime {
                            // Seek once, when the finger lifts
                            viewModel.engine.seek(to: time)
                            dragTime = nil
                        }
                    })
                    .tint(.primary)

                    HStack {
                        Text(formatTime(dragTime ?? viewModel.engine.currentTime))
                        Spacer()
                        Text("-" + formatTime(track.duration - (dragTime ?? viewModel.engine.currentTime)))
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 30)
                .padding(.top, 10)

                HStack(spacing: 40) {
                    Button(action: { viewModel.engine.isShuffle.toggle() }) {
                        Image(systemName: "shuffle").font(.title2).foregroundColor(viewModel.engine.isShuffle ? .blue : .primary)
                    }
                    Button(action: { viewModel.engine.previousTrack() }) {
                        Image(systemName: "backward.fill").font(.title)
                    }
                    Button(action: { viewModel.engine.togglePlayback() }) {
                        Image(systemName: viewModel.engine.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 65))
                    }
                    Button(action: { viewModel.engine.nextTrack() }) {
                        Image(systemName: "forward.fill").font(.title)
                    }
                    Button(action: { viewModel.engine.repeatMode = viewModel.engine.repeatMode.next }) {
                        Image(systemName: viewModel.engine.repeatMode == .one ? "repeat.1" : "repeat")
                            .font(.title2)
                            .foregroundColor(viewModel.engine.repeatMode == .off ? .primary : .blue)
                    }
                }
                .foregroundColor(.primary)
                .padding(.top, 20)
                .padding(.bottom, 40)
            }
        }
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        guard !time.isNaN && !time.isInfinite else { return "0:00" }
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
