import AVKit
import AVFoundation
import PluginHEVCDecoder
import os
import ReelPodDomain
import KernelCore
import ProviderReelPod
import ReelPodSuperLogKit
import SwiftUI

/// SwiftUI view that renders the video player using AVPlayer (default) or the
/// HEVC decoder's OpenGL view (when `playback.engine == .hevcDecoder`).
///
/// ## Platform Strategy
///
/// - **macOS**: Both AVPlayer and HEVC (via libmpv + CAOpenGLLayer) are supported.
///   The HEVC renderer is loaded from `HEVCDecoderPlugin` via the kernel service
///   registry. HEVC files are routed through libmpv for reliable hardware decoding.
/// - **iOS**: Only AVPlayer is supported. HEVC files are played through AVPlayer
///   which handles them natively on iOS 11+ (A10 Fusion or later). Use
///   `iOSPlaybackPlugin` instead of this plugin on iOS.
public struct PlaybackContentView: View, SuperLog {
    public nonisolated static let emoji = "▶️"
    public nonisolated static let author = "PlaybackContentView"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "playback.view")

    @ObservedObject var playback: PlaybackPluginImpl

    public init(playback: PlaybackPluginImpl) {
        self.playback = playback
    }

    public var body: some View {
        GeometryReader { _ in
            if playback.currentItem != nil {
                ZStack {
                    // Video rendering layer
                    videoRenderer

                    // State overlays (loading, paused, error) on top of video
                    switch playback.playerState {
                    case .idle, .loading:
                        loadingView
                    case .downloading(let progress):
                        downloadingProgressView(progress: progress)
                    case .playing:
                        Color.clear
                    case .paused, .finished:
                        pausedView
                    case .failed(let message):
                        errorView(message: message)
                    }
                }
            } else {
                noVideoView
            }
        }
        .accessibilityIdentifier("reelpod.playbackContent")
        .accessibilityValue(playback.currentItem?.title ?? "")
    }

    /// The video rendering layer. Shows HEVC renderer (via libmpv +
    /// CAOpenGLLayer) when `playback.engine == .hevcDecoder`, otherwise AVPlayer.
    @ViewBuilder
    private var videoRenderer: some View {
        // HEVC engine: render via MPV's CAOpenGLLayer (macOS-only)
        #if os(macOS)
        if let hevcPlayer = playback.hevcPlayer {
            HEVCVideoContainerView(player: hevcPlayer)
        }
        #endif
        // AVPlayer engine: render via SwiftUI's VideoPlayer
        if let player = playback.player {
            VideoPlayer(player: player)
        }
    }

    private var noVideoView: some View {
        ContentUnavailableView {
            Label(String(localized: "No Video Selected", bundle: .module), systemImage: "play.rectangle")
        } description: {
            Text(String(localized: "Select a video from the library to start playback.", bundle: .module))
        }
    }

    private func downloadingProgressView(progress: Double) -> some View {
        ZStack {
            Color.black
            VStack(spacing: 20) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.5)

                if let item = playback.currentItem {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("reelpod.playbackTitle")
                }

                VStack(spacing: 8) {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(.cyan)
                        .frame(width: 200)

                    Text("\(String(localized: "Downloading from iCloud…", bundle: .module)) \(Int(progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
    }

    private var loadingView: some View {
        ZStack {
            Color.black
            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.5)
                if let item = playback.currentItem {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("reelpod.playbackTitle")
                }
            }
            .padding()
        }
    }

    private var pausedView: some View {
        ZStack {
            Color.black
            VStack(spacing: 16) {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)

                if let item = playback.currentItem {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("reelpod.playbackTitle")
                }

                if playback.currentTime > 0 {
                    Button {
                        playback.resume()
                    } label: {
                        Label(String(localized: "Resume", bundle: .module), systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
    }

    private func errorView(message: String) -> some View {
        ZStack {
            Color.black
            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.red)

                Text(String(localized: "Playback Error", bundle: .module))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)

                if let item = playback.currentItem {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("reelpod.playbackTitle")
                }

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Button {
                    if let url = playback.currentItemURL {
                        playback.play(url: url)
                    }
                } label: {
                    Label(String(localized: "Retry", bundle: .module), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
}

/// Minimal playback controls (play/pause, seek, time display).
struct PlaybackControlsOverlay: View {
    @ObservedObject var playback: PlaybackPluginImpl

    var body: some View {
        HStack(spacing: 20) {
            Button { playback.pause() } label: {
                Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2)
            }
            .disabled(playback.currentItem == nil)

            Slider(
                value: Binding(
                    get: { playback.currentTime },
                    set: { playback.seek(to: $0) }
                ),
                in: 0...max(playback.duration, 1)
            )
            .disabled(playback.currentItem == nil)

            Text(formatTime(playback.currentTime))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 50)

            Text(formatTime(playback.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(width: 50)
        }
        .padding()
        .background(.ultraThinMaterial)
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "0:00" }
        let total = Int(max(seconds, 0))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}
