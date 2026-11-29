import SwiftUI

struct MusicPlayerView: View {
    @Bindable var viewModel: PlayerViewModel
    @Environment(\.dismiss) private var dismiss
    // "Compact" height means the phone is held sideways
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    // Where the thumb is while a finger is on the time bar; nil otherwise
    @State private var dragTime: TimeInterval?
    @State private var showingQueue = false
    // Tapping the picture hides everything around it, and tapping again brings it back
    @State private var showingControls = true
    // How far a finger has dragged the player down; goes back to 0 when the finger lifts
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.3))) private var dragOffset: CGFloat = 0
    // Takes the player the rest of the way off the screen after a swipe
    @State private var closingOffset: CGFloat = 0

    private let speeds: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 2]
    private let sleepMinutes = [5, 15, 30, 45, 60]
    private let barColor = Color(white: 0.08)

    private var engine: AudioEngine { viewModel.engine }

    // Always shown when nothing is loaded, so the close button cannot get lost
    private var controlsVisible: Bool { showingControls || engine.currentTrack == nil }

    var body: some View {
        Group {
            if verticalSizeClass == .compact {
                sidewaysLayout
            } else {
                uprightLayout
            }
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(.white)
        // Move the screen as one piece, so the bars do not re-arrange themselves on the way down
        .geometryGroup()
        .offset(y: max(dragOffset, closingOffset))
        // Lets the library show behind the player while it is dragged down
        .presentationBackground(.clear)
        .statusBarHidden(!controlsVisible)
        .persistentSystemOverlays(controlsVisible ? .automatic : .hidden)
        .sheet(isPresented: $showingQueue) { QueueView(engine: engine) }
    }

    // MARK: - Gestures

    private func toggleControls() {
        withAnimation(.easeInOut(duration: 0.25)) { showingControls.toggle() }
    }

    // Swiping down on the picture closes the player, like the close button
    private var swipeDownToClose: some Gesture {
        // Measured against the screen, because the view moves under the finger
        DragGesture(minimumDistance: 15, coordinateSpace: .global)
            .updating($dragOffset) { value, offset, _ in
                // Ignore sideways and upward swipes
                if value.translation.height > abs(value.translation.width) {
                    offset = value.translation.height
                }
            }
            .onEnded { value in
                let distance = value.translation.height
                // Far enough, or a quick flick
                guard distance > abs(value.translation.width),
                      distance > 120 || value.predictedEndTranslation.height > 300 else { return }
                closingOffset = distance
                // Finish the slide ourselves, then remove the screen without a second animation.
                // 1500 points is taller than any iPhone.
                withAnimation(.easeOut(duration: 0.35)) {
                    closingOffset = 1500
                } completion: {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { viewModel.showPlayer = false }
                }
            }
    }

    // MARK: - Layouts

    private var uprightLayout: some View {
        VStack(spacing: 0) {
            if controlsVisible {
                topBar
                    .background(barColor.ignoresSafeArea(edges: .top))
                    .transition(.opacity)
            }

            // The title and picture: tap to hide or show the controls, swipe down to close
            VStack(spacing: 0) {
                if let track = engine.currentTrack {
                    if controlsVisible {
                        titleText(for: track).transition(.opacity)
                    }
                    // Takes all the space left over, edge to edge
                    media(for: track)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { toggleControls() }
            .gesture(swipeDownToClose)
            .accessibilityAction(named: "Show or hide controls") { toggleControls() }

            if controlsVisible {
                VStack(spacing: 22) {
                    transportButtons
                    volumeRow
                    toolButtons
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .background(barColor.ignoresSafeArea(edges: .bottom))
                .transition(.opacity)
            }
        }
        // With the controls gone, the picture is centred on the whole screen
        .ignoresSafeArea(edges: controlsVisible ? [] : .all)
    }

    // The picture fills the screen, with the controls on top of it
    private var sidewaysLayout: some View {
        ZStack {
            if let track = engine.currentTrack {
                media(for: track)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
            }
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { toggleControls() }
                .gesture(swipeDownToClose)
                .accessibilityAction(named: "Show or hide controls") { toggleControls() }

            if controlsVisible {
                VStack {
                    topBar.background(Color.black.opacity(0.6).ignoresSafeArea(edges: [.top, .horizontal]))
                    Spacer()
                    transportButtons
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                        .frame(maxWidth: 460)
                        .background(.black.opacity(0.6), in: Capsule())
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Parts

    private var topBar: some View {
        // The length is 0 if it could not be read at import
        let duration = engine.currentTrack?.duration ?? 0
        let length = duration.isFinite && duration > 0 ? duration : 1
        let shownTime = dragTime ?? engine.currentTime

        return HStack(spacing: 10) {
            iconButton("chevron.down", label: "Close player") { dismiss() }

            Text(formatTime(shownTime)).font(.footnote).monospacedDigit()
            Slider(value: Binding(
                get: { min(shownTime, length) },
                set: { newTime in
                    if dragTime == nil {
                        engine.seek(to: newTime)
                    } else {
                        dragTime = newTime
                    }
                }
            ), in: 0...length, onEditingChanged: { isDragging in
                if isDragging {
                    dragTime = engine.currentTime
                } else if let time = dragTime {
                    // Seek once, when the finger lifts
                    engine.seek(to: time)
                    dragTime = nil
                }
            })
            .tint(.white)
            .disabled(engine.currentTrack == nil)
            Text(formatTime(duration)).font(.footnote).monospacedDigit()

            iconButton("list.bullet", label: "Queue") { showingQueue = true }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private func titleText(for track: AudioTrack) -> some View {
        VStack(spacing: 2) {
            Text(track.displayName).font(.title3).bold()
            if let artist = track.artist, !artist.isEmpty {
                Text(artist).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func media(for track: AudioTrack) -> some View {
        if track.isVideo && !engine.isAudioOnly {
            VideoSurface(player: engine.player)
        } else if let data = track.artworkData, let image = UIImage(data: data) {
            // Keeps the picture's own shape
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .overlay(alignment: .bottom) { audioOnlyBadge(for: track) }
        } else {
            Image(systemName: "music.note")
                .font(.system(size: 100))
                .foregroundStyle(.secondary)
        }
    }

    // Without this, the still picture of a video looks like a frozen video
    @ViewBuilder
    private func audioOnlyBadge(for track: AudioTrack) -> some View {
        if track.isVideo {
            Label("Audio only", systemImage: "headphones")
                .font(.footnote.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.black.opacity(0.7), in: Capsule())
                .padding(.bottom, 10)
        }
    }

    private var transportButtons: some View {
        HStack {
            iconButton(engine.repeatMode == .one ? "repeat.1" : "repeat",
                       label: repeatLabel, isOn: engine.repeatMode != .off) {
                engine.repeatMode = engine.repeatMode.next
            }
            Spacer()
            iconButton("backward.fill", label: "Previous", size: 30) { engine.previousTrack() }
            Spacer()
            iconButton(engine.isPlaying ? "pause.fill" : "play.fill",
                       label: engine.isPlaying ? "Pause" : "Play", size: 46) {
                engine.togglePlayback()
            }
            Spacer()
            iconButton("forward.fill", label: "Next", size: 30) { engine.nextTrack() }
            Spacer()
            iconButton("shuffle", label: engine.isShuffle ? "Shuffle on" : "Shuffle off", isOn: engine.isShuffle) {
                engine.isShuffle.toggle()
            }
        }
    }

    private var volumeRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
            VolumeSlider().frame(height: 30)
            Image(systemName: "speaker.wave.3.fill")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private var toolButtons: some View {
        let isVideo = engine.currentTrack?.isVideo == true

        return HStack {
            iconButton("gobackward.10", label: "Back 10 seconds") { engine.skip(by: -10) }
            Spacer()
            iconButton("goforward.10", label: "Forward 10 seconds") { engine.skip(by: 10) }
            Spacer()
            speedMenu
            Spacer()
            // Only videos have a picture to turn off
            iconButton("headphones", label: engine.isAudioOnly ? "Audio only on" : "Audio only off",
                       isOn: isVideo && engine.isAudioOnly) {
                engine.isAudioOnly.toggle()
            }
            .disabled(!isVideo)
            .opacity(isVideo ? 1 : 0.35)
            Spacer()
            sleepMenu
        }
    }

    private var speedMenu: some View {
        Menu {
            Picker("Speed", selection: Binding(get: { engine.speed }, set: { engine.setSpeed($0) })) {
                ForEach(speeds, id: \.self) { speed in
                    Text(speedText(speed)).tag(speed)
                }
            }
        } label: {
            Text(speedText(engine.speed))
                .font(.title3.bold())
                .foregroundStyle(engine.speed == 1 ? Color.white : Color.blue)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Playback speed")
    }

    private var sleepMenu: some View {
        Menu {
            if let deadline = engine.sleepDeadline {
                Text("Stops at \(deadline.formatted(date: .omitted, time: .shortened))")
            }
            Picker("Sleep Timer", selection: Binding(get: { engine.sleepTimer }, set: { engine.setSleepTimer($0) })) {
                Text("Off").tag(SleepTimer.off)
                ForEach(sleepMinutes, id: \.self) { minutes in
                    Text("\(minutes) minutes").tag(SleepTimer.minutes(minutes))
                }
                Text("End of this track").tag(SleepTimer.endOfTrack)
            }
        } label: {
            Image(systemName: engine.sleepTimer == .off ? "moon" : "moon.fill")
                .font(.title2)
                .foregroundStyle(engine.sleepTimer == .off ? Color.white : Color.blue)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Sleep timer")
    }

    private func iconButton(_ symbol: String, label: String, size: CGFloat = 22, isOn: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .foregroundStyle(isOn ? Color.blue : Color.white)
                // Big enough to hit comfortably
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Text

    private var repeatLabel: String {
        switch engine.repeatMode {
        case .off: return "Repeat off"
        case .all: return "Repeat all"
        case .one: return "Repeat one"
        }
    }

    private func speedText(_ speed: Float) -> String {
        // 1.0 shows as "1×", 1.25 as "1.25×"
        "\(Double(speed).formatted())×"
    }

    private func formatTime(_ time: TimeInterval) -> String {
        guard !time.isNaN && !time.isInfinite else { return "0:00" }
        let total = Int(time)
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
