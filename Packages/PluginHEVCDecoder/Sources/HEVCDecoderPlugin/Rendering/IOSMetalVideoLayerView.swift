#if os(iOS)
import SwiftUI
import CoreVideo
import CoreMedia
import os
import ReelPodSuperLogKit

/// SwiftUI wrapper for `IOSMetalVideoView`.
///
/// Forwards `IOSHEVCPlayer.onVideoFrame` to the underlying Metal view's
/// `setPixelBuffer(_:)`. The Metal view renders the latest pixel buffer
/// on each vsync via its own `CADisplayLink`, so no per-frame callback
/// scheduling is needed.
public struct IOSMetalVideoLayerView: UIViewRepresentable, SuperLog {
    nonisolated public static let emoji = "🎞️"
    nonisolated public static let author = "IOSMetalVideoLayerView"
    nonisolated public static let verbose = false
    nonisolated public static let logger = Logger(subsystem: "com.coffic.reelpod", category: "ios.metal.layer")

    @ObservedObject public var player: IOSHEVCPlayer

    public init(player: IOSHEVCPlayer) {
        self.player = player
    }

    public func makeUIView(context: Context) -> IOSMetalVideoView {
        let view = IOSMetalVideoView()
        context.coordinator.attach(player: player, to: view)
        return view
    }

    public func updateUIView(_ uiView: IOSMetalVideoView, context: Context) {
        // Re-attach on player swap (SwiftUI may reuse the view).
        context.coordinator.attach(player: player, to: uiView)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    @MainActor
    public final class Coordinator {
        private var frameObserver: ((CVPixelBuffer, CMTime) -> Void)?
        private weak var attachedPlayer: IOSHEVCPlayer?
        private weak var attachedView: IOSMetalVideoView?

        func attach(player: IOSHEVCPlayer, to view: IOSMetalVideoView) {
            if attachedPlayer === player, attachedView === view { return }

            if let prev = attachedPlayer {
                prev.onVideoFrame = nil
                prev.onSessionReady = nil
            }

            attachedPlayer = player
            attachedView = view

            player.onVideoFrame = { [weak view] pixelBuffer, _ in
                view?.setPixelBuffer(pixelBuffer)
            }
            // Bridge video dimensions so the Metal view can compute a
            // letterboxed drawableSize (keeps video aspect fit).
            player.onSessionReady = { [weak view] formatDesc in
                let dims = CMVideoFormatDescriptionGetDimensions(formatDesc)
                view?.setVideoSize(CGSize(width: Int(dims.width), height: Int(dims.height)))
            }
            if IOSMetalVideoLayerView.verbose {
                IOSMetalVideoLayerView.logger.info("\(IOSMetalVideoLayerView.t)attach: wired onVideoFrame → setPixelBuffer, onSessionReady → setVideoSize")
            }
        }
    }
}
#endif
