import SwiftUI
import MediaPlayer

/// Apple's own volume slider. It changes the phone's volume, so it stays in step with the side buttons.
/// It is empty in the simulator, which has no system volume.
struct VolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.tintColor = .white
        return view
    }

    func updateUIView(_ view: MPVolumeView, context: Context) {}
}
