import SwiftUI
import VLCKitSPM
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

// MARK: - VLCPlayerController

/// A controller that wraps ``VLCMediaPlayer`` and exposes playback state to SwiftUI.
@MainActor
public final class VLCPlayerController: NSObject, ObservableObject, VLCMediaPlayerDelegate {

    // MARK: Published State

    @Published public private(set) var isPlaying = false
    @Published public private(set) var currentTime: TimeInterval = 0
    @Published public private(set) var duration: TimeInterval = 0
    @Published public private(set) var position: Double = 0
    @Published public private(set) var state: VLCMediaPlayerState = .stopped
    @Published public private(set) var hasError = false
    @Published public var playbackRate: Float = 1.0 {
        didSet { player?.rate = playbackRate }
    }

    // MARK: Private

    private var player: VLCMediaPlayer?
    private var timeTimer: Timer?
    private var vlcView: AnyObject?

    // MARK: Init

    public override init() {
        super.init()
    }

    // MARK: - Setup

    /// Configures the VLC player with a video view.
    /// Must be called before ``play(url:)``.
    public func setup(videoView: Any) {
        vlcView = videoView as? AnyObject
        let p = VLCMediaPlayer()
        p.delegate = self
        p.drawable = videoView
        player = p
    }

    // MARK: - Playback

    public func play(url: URL) {
        guard let player else { return }
        let media = VLCMedia(url: url)
        player.media = media
        player.play()
    }

    public func pause() {
        player?.pause()
    }

    public func resume() {
        player?.play()
    }

    public func stop() {
        player?.stop()
        stopTimeTimer()
    }

    public func seek(to time: TimeInterval) {
        player?.time = VLCTime(int: Int32(time * 1000))
    }

    // MARK: - VLCMediaPlayerDelegate

    public nonisolated func mediaPlayerStateChanged(_ aNotification: Notification) {
        Task { @MainActor in
            let newState = player?.state ?? .stopped
            state = newState
            isPlaying = newState == .playing
            hasError = newState == .error

            if newState == .playing || newState == .paused {
                let length = player?.media?.length
                duration = TimeInterval((length?.intValue ?? 0)) / 1000.0
                startTimeTimer()
            }

            if newState == .stopped || newState == .error {
                stopTimeTimer()
            }
        }
    }

    public nonisolated func mediaPlayerTimeChanged(_ aNotification: Notification) {
        Task { @MainActor in
            currentTime = TimeInterval((player?.time.intValue ?? 0)) / 1000.0
            if duration > 0 {
                position = currentTime / duration
            } else {
                position = Double(player?.position ?? 0)
            }
        }
    }

    // MARK: - Timer

    private func startTimeTimer() {
        stopTimeTimer()
        timeTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let player = self.player else { return }
                self.currentTime = TimeInterval(player.time.intValue) / 1000.0
                if self.duration > 0 {
                    self.position = self.currentTime / self.duration
                }
            }
        }
    }

    private func stopTimeTimer() {
        timeTimer?.invalidate()
        timeTimer = nil
    }
}

// MARK: - VLC Video View

/// A SwiftUI view that renders video using VLCKit's native video view.
public struct VLCVideoContainerView: View {
    @ObservedObject public var controller: VLCPlayerController

    public init(controller: VLCPlayerController) {
        self.controller = controller
    }

    public var body: some View {
        #if os(macOS)
        VLCVideoNSViewRepresentable(controller: controller)
        #else
        VLCVideoUIViewRepresentable(controller: controller)
        #endif
    }
}

#if os(macOS)
public struct VLCVideoNSViewRepresentable: NSViewRepresentable {
    public let controller: VLCPlayerController

    public func makeNSView(context: Context) -> VLCVideoNSView {
        let view = VLCVideoNSView()
        view.configure(with: controller)
        return view
    }

    public func updateNSView(_ nsView: VLCVideoNSView, context: Context) {}
}

public final class VLCVideoNSView: NSView {
    public let vlcView = VLCVideoView()
    private var controllerRef: VLCPlayerController?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        vlcView.fillScreen = false
        vlcView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vlcView)
        NSLayoutConstraint.activate([
            vlcView.topAnchor.constraint(equalTo: topAnchor),
            vlcView.bottomAnchor.constraint(equalTo: bottomAnchor),
            vlcView.leadingAnchor.constraint(equalTo: leadingAnchor),
            vlcView.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    public func configure(with controller: VLCPlayerController) {
        self.controllerRef = controller
        controller.setup(videoView: vlcView)
    }

    public override func layout() {
        super.layout()
        // Re-configure VLC drawable when view size changes (frame may be 0 on first make)
        if let controller = controllerRef, bounds.width > 0, bounds.height > 0 {
            controller.setup(videoView: vlcView)
        }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
#else
public struct VLCVideoUIViewRepresentable: UIViewRepresentable {
    public let controller: VLCPlayerController

    public func makeUIView(context: Context) -> VLCVideoUIView {
        let view = VLCVideoUIView()
        controller.setup(videoView: view)
        return view
    }

    public func updateUIView(_ uiView: VLCVideoUIView, context: Context) {}
}

public final class VLCVideoUIView: UIView {
    public override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
#endif
