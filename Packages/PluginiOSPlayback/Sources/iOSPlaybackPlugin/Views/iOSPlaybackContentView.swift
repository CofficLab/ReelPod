import AVKit
import AVFoundation
import PluginHEVCDecoder
import os
import ReelPodDomain
import ReelPodSuperLogKit
import SwiftUI

/// iOS-only playback content view using AVPlayer exclusively.
///
/// This view renders video using SwiftUI's built-in `VideoPlayer`, which wraps
/// AVPlayer and provides native iOS controls. No HEVC decoder, libmpv, or FFmpeg
/// dependencies.
public struct iOSPlaybackContentView: View, SuperLog {
    public nonisolated static let emoji = "▶️"
    public nonisolated static let author = "iOSPlaybackContentView"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "ios.playback.view")

    @ObservedObject var playback: iOSPlaybackPluginImpl

    public init(playback: iOSPlaybackPluginImpl) {
        self.playback = playback
    }

    public var body: some View {
        GeometryReader { _ in
            if playback.currentItem != nil {
                ZStack {
                    // Render layer: AVPlayer (H.264 / hvc1) OR VideoToolbox self-render (hev1 HEVC).
                    videoRenderer

                    // State overlays on top of video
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
                .onChange(of: playback.playerState) { newState in
                    if Self.verbose { Self.logger.info("\(Self.t)播放器状态 → \(String(describing: newState))") }
                }
                .onAppear {
                    if Self.verbose { Self.logger.info("\(Self.t)onAppear 当前状态=\(String(describing: playback.playerState)) 引擎=\(String(describing: playback.playbackEngine))") }
                }
            } else {
                noVideoView
            }
        }
        .accessibilityIdentifier("reelpod.playbackContent")
        .accessibilityValue(playback.currentItem?.title ?? "")
    }

    /// Renders the video through the active engine.
    @ViewBuilder
    private var videoRenderer: some View {
        switch playback.playbackEngine {
        case .avPlayer:
            if let player = playback.player {
                VideoPlayer(player: player)
                    .disabled(true)
            }
        case .hevcDecoder:
            // IOSMetalVideoLayerView wires IOSHEVCPlayer.onVideoFrame to a
            // CAMetalLayer-backed UIView that vsync-renders the latest
            // decoded pixel buffer. This replaces AVSampleBufferDisplayLayer,
            // which has known issues rendering VT-decoded IOSurface NV12 on iOS.
            // iOS-only：该包声明 macOS 仅用于满足 SPM 平台校验，macOS 不使用
            // HEVC 自渲染链路（macOS 走 PlaybackPlugin/libmpv）。
            #if os(iOS)
            IOSMetalVideoLayerView(player: playback.hevcPlayer)
            #else
            EmptyView()
            #endif
        }
    }

    private var noVideoView: some View {
        ContentUnavailableView {
            Label("No Video Selected", systemImage: "play.rectangle")
        } description: {
            Text("Select a video from the library to start playback.")
        }
    }

    private func downloadingProgressView(progress: Double) -> some View {
        // progress < 0 is a sentinel meaning "downloading but no percentage
        // available" (some iCloud files don't report size); show a spinner only.
        let hasPercentage = progress >= 0
        return ZStack {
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
                }

                if hasPercentage {
                    VStack(spacing: 8) {
                        ProgressView(value: progress)
                            .progressViewStyle(.linear)
                            .tint(.cyan)
                            .frame(width: 200)

                        Text("Downloading from iCloud… \(Int(progress * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Downloading from iCloud…")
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
                }

                if playback.currentTime > 0 {
                    Button {
                        playback.resume()
                    } label: {
                        Label("Resume", systemImage: "play.fill")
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

                Text("Playback Error")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)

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
                    Label("Retry", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
}
