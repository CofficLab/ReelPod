#if os(macOS)
import Foundation
import ReelPodMPVKit
import Combine
import os
import ReelPodDomain
import ReelPodSuperLogKit

/// MPV-based HEVC player using libmpv (modeled after IINA).
///
/// Replaces the FFmpeg + VideoToolbox path that was broken by VLCKit's decoder pool
/// collision (persistent -12906 kVTVideoDecoderNotAvailableNow). Uses libmpv which
/// manages its own VideoToolbox decoder pool separately from VLCKit.
public final class HEVCVideoPlayer: ObservableObject, SuperLog {

    @Published public var currentTime: Double = 0
    @Published public var duration: Double = 0
    @Published public var isPlaying: Bool = false
    @Published public var playerState: PlaybackState = .idle
    @Published public var playerError: String?

    public var playbackRate: Double = 1.0 {
        didSet {
            mpvPlayer.playbackRate = playbackRate
        }
    }

    private let mpvPlayer = MPVPlayer()

    public nonisolated static let emoji = "🎞️"
    public nonisolated static let author = "HEVCVideoPlayer"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "hevc.mpv")

    /// Internal MPVPlayer reference for video rendering.
    var mpvPlayerRef: MPVPlayer {
        return mpvPlayer
    }

    private var cancellables = Set<AnyCancellable>()

    public init() {
        // Bridge MPVPlayer state to our published properties
        mpvPlayer.$currentTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] time in
                self?.currentTime = time
            }
            .store(in: &cancellables)

        mpvPlayer.$duration
            .receive(on: DispatchQueue.main)
            .sink { [weak self] dur in
                self?.duration = dur
            }
            .store(in: &cancellables)

        mpvPlayer.$isPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] playing in
                self?.isPlaying = playing
            }
            .store(in: &cancellables)

        mpvPlayer.$playerState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                switch state {
                case .idle:
                    self?.playerState = .idle
                case .loading:
                    self?.playerState = .loading
                case .playing:
                    self?.playerState = .playing
                case .paused:
                    self?.playerState = .paused
                case .finished:
                    self?.playerState = .finished
                case .failed(let msg):
                    self?.playerState = .failed(message: msg)
                }
            }
            .store(in: &cancellables)

        mpvPlayer.$playerError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                self?.playerError = error
            }
            .store(in: &cancellables)
    }

    public func play(url: URL) {
        if Self.verbose {
            Self.logger.info("\(Self.t)HEVC play (MPV): \(url.lastPathComponent)")
        }
        playerState = .loading
        mpvPlayer.play(url: url)
    }

    public func pause() {
        mpvPlayer.pause()
        playerState = .paused
    }

    public func resume() {
        mpvPlayer.resume()
        playerState = .playing
    }

    public func stop() {
        mpvPlayer.stop()
        playerState = .idle
    }

    public func seek(to time: TimeInterval) {
        mpvPlayer.seek(to: time)
    }
}
#endif
