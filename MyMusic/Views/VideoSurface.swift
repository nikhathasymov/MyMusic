import SwiftUI
import AVFoundation

/// Shows the player's picture in the video's own shape, without Apple's built-in controls.
struct VideoSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerView {
        PlayerLayerView(player: player)
    }

    func updateUIView(_ view: PlayerLayerView, context: Context) {}
}

/// A plain view whose layer draws video.
final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    private let player: AVPlayer

    init(player: AVPlayer) {
        self.player = player
        super.init(frame: .zero)
        // Fit the whole picture inside the view without stretching or cropping it
        playerLayer.videoGravity = .resizeAspect
        // Let SwiftUI handle taps
        isUserInteractionEnabled = false
        if UIApplication.shared.applicationState != .background { attach() }

        // iOS can pause a video whose picture is attached to a screen nobody can see,
        // so detach the picture in the background and the sound carries on
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(detach), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(attach), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("This view is only created in code")
    }

    @objc private func attach() {
        playerLayer.player = player
    }

    @objc private func detach() {
        playerLayer.player = nil
    }
}
