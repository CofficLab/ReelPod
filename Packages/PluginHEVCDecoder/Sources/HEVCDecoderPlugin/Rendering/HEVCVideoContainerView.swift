#if os(macOS)
import SwiftUI
import ReelPodMPVKit

/// SwiftUI view that hosts an MPV video renderer.
///
/// Replaces the FFmpeg + VideoToolbox + Metal pipeline. Uses libmpv's OpenGL
/// render API via MPVVideoView (modeled after IINA's MPVController + CAOpenGLLayer).
public struct HEVCVideoContainerView: View {
    @ObservedObject var player: HEVCVideoPlayer

    public init(player: HEVCVideoPlayer) {
        self.player = player
    }

    public var body: some View {
        // Access the underlying MPVPlayer to render via MPVVideoView
        MPVVideoView(player: player.mpvPlayerRef)
    }
}
#endif