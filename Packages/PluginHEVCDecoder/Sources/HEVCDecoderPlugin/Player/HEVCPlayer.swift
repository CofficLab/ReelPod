#if os(macOS)
import Foundation
import FFmpegC
import ReelPodDomain
import CoreMedia
import CoreVideo
import os

/// Lightweight contract exposed by HEVCDecoderPlugin for kernel integration.
///
/// Mirrors the subset of `PlaybackProviding` that the decoder engine implements,
/// so the kernel can route HEVC playback through this player instead of AVPlayer.
@MainActor
public protocol HEVCDecoderPlayer: AnyObject, ObservableObject {
    var currentItemURL: URL? { get }
    var playerState: PlaybackState { get }
    var playerError: String? { get }
    var isPlaying: Bool { get }
    var currentTime: TimeInterval { get }
    var duration: TimeInterval { get }
    var videoSize: CGSize { get }

    func play(url: URL)
    func pause()
    func resume()
    func stop()
    func seek(to time: TimeInterval)
}

/// Orchestrates FFmpeg-based HEVC playback.
///
/// Phase 1 implementation: spawns a single decode thread that demuxes packets,
/// feeds them to a video decoder (with VideoToolbox hwaccel when available), and
/// publishes decoded CVPixelBuffer frames via a callback. Audio decoding and
/// rendering are added in Phase 2.
@MainActor
public final class HEVCPlayer: HEVCDecoderPlayer {

    public static let emoji = "🎞️"
    public static let author = "HEVCPlayer"

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "hevc.player")
    private let demuxer = FFmpegDemuxer()
    private let videoDecoder = FFmpegDecoder()
    private let audioDecoder = FFmpegAudioDecoder()
    private var decodeTask: Task<Void, Never>?

    @Published public private(set) var currentItemURL: URL?
    @Published public private(set) var playerState: PlaybackState = .idle
    @Published public private(set) var playerError: String?
    @Published public private(set) var isPlaying = false
    @Published public private(set) var currentTime: TimeInterval = 0
    @Published public private(set) var duration: TimeInterval = 0
    @Published public private(set) var videoSize: CGSize = .zero

    /// Callback invoked on the main thread for each decoded video frame.
    /// The pixel buffer is owned by FFmpeg; do NOT release it. It remains valid
    /// until the next frame is delivered.
    public var onVideoFrame: ((CVPixelBuffer, TimeInterval) -> Void)?

    public init() {
        HardwareDecodeCapabilities.shared.checkCapabilities()
    }

    deinit {
        decodeTask?.cancel()
    }

    // MARK: - HEVCDecoderProviding

    public func play(url: URL) {
        if Self.verbose {
            log.info("HEVC play: \(url.lastPathComponent)")
        }
        stop()

        currentItemURL = url
        playerError = nil
        playerState = .loading
        isPlaying = false
        currentTime = 0
        duration = 0

        // Run the decode loop on a background thread (Task.detached) so FFmpeg's
        // synchronous demux/decode calls don't block the MainActor. UI updates
        // (currentTime, playerState, onVideoFrame) hop back to MainActor inside.
        decodeTask = Task.detached(priority: .userInitiated) { [weak self] in
            await self?.runDemuxLoop(url: url)
        }
    }

    public func pause() {
        decodeTask?.cancel()
        isPlaying = false
        playerState = .paused
    }

    public func resume() {
        isPlaying = true
        playerState = .playing
    }

    public func stop() {
        decodeTask?.cancel()
        decodeTask = nil
        demuxer.close()
        videoDecoder.close()
        audioDecoder.close()
        currentItemURL = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        videoSize = .zero
        playerState = .idle
    }

    public func seek(to time: TimeInterval) {
        do {
            try demuxer.seek(toSeconds: time)
            currentTime = time
            try? videoDecoder.flush()
            try? audioDecoder.flush()
        } catch {
            playerError = "Seek failed: \(error)"
        }
    }

    // MARK: - Demux + Decode Loop

    private func runDemuxLoop(url: URL) async {
        do {
            try demuxer.open(url: url)

            // Probe video stream.
            // Note: We intentionally use FFmpeg's SOFTWARE HEVC decode path because
            // the VideoToolbox hwaccel path is unavailable on this Mac (decoder
            // is held by VLCKit pulled in transitively via ReelPodSession).
            // FFmpeg's software HEVC decoder is correct but slow — for production
            // the proper fix is to fully decouple HEVC player from VLCKit (separate process or
            // out-of-process video rendering).
            let videoStream = demuxer.videoStream
            let useVT = false

            if Self.verbose {
                log.info("Demux OK: video=\(videoStream?.codecName ?? "none") audio=\(self.demuxer.audioStream?.codecName ?? "none") useVideoToolbox=\(useVT)")
            }

            if let video = videoStream {
                let fmtCtx = demuxer.contextForTesting
                if let fmtCtx = fmtCtx,
                   let streams = fmtCtx.pointee.streams,
                   let streamPtr = streams[Int(video.index)],
                   let codecPar = streamPtr.pointee.codecpar {
                    let mode: FFmpegDecoder.AccelMode = useVT ? .videotoolbox : .software
                    try videoDecoder.open(configuration: .init(
                        codecId: video.codecId,
                        codecParameters: codecPar,
                        accelMode: mode
                    ))
                }
                videoSize = CGSize(width: Int(video.width), height: Int(video.height))
            }

            if let audio = demuxer.audioStream {
                let fmtCtx = demuxer.contextForTesting
                if let fmtCtx = fmtCtx,
                   let streams = fmtCtx.pointee.streams,
                   let streamPtr = streams[Int(audio.index)],
                   let codecPar = streamPtr.pointee.codecpar {
                    try audioDecoder.open(codecParameters: codecPar)
                }
            }

            duration = demuxer.durationSeconds
            playerState = .playing
            isPlaying = true

            // Main decode loop
            while !Task.isCancelled {
                guard let packet = try demuxer.readPacket() else {
                    // EOF
                    if Self.verbose { log.info("Demux EOF") }
                    playerState = .finished
                    isPlaying = false
                    break
                }

                let packetStreamIndex = packet.pointee.stream_index

                if let video = self.demuxer.videoStream, packetStreamIndex == video.index {
                    // Send to video decoder
                    if let frame = try videoDecoder.decode(packet: packet) {
                        self.deliverVideoFrame(frame)
                    }
                } else if let audio = self.demuxer.audioStream, packetStreamIndex == audio.index {
                    // Send to audio decoder (Phase 2: feed AVAudioEngine)
                    _ = try? audioDecoder.decode(packet: packet)
                }

                var packetToFree: UnsafeMutablePointer<AVPacket>? = packet
                av_packet_free(&packetToFree)
            }
        } catch {
            playerError = error.localizedDescription
            playerState = .failed(message: error.localizedDescription)
            isPlaying = false
            log.error("HEVC playback failed: \(error.localizedDescription)")
        }
    }

    private func deliverVideoFrame(_ frame: UnsafeMutablePointer<AVFrame>) {
        let pts = frame.pointee.pts
        let timebase = demuxer.videoStream?.timeBase ?? AVRational(num: 1, den: AV_TIME_BASE)
        let ptsSeconds: Double
        if timebase.den > 0 && timebase.num > 0 {
            ptsSeconds = Double(pts) * Double(timebase.num) / Double(timebase.den)
        } else {
            ptsSeconds = 0
        }
        currentTime = ptsSeconds

        // Extract CVPixelBuffer if VideoToolbox hwaccel, otherwise skip rendering for now
        do {
            let pixelBuffer = try FFmpegHardwareAccel.extractPixelBuffer(from: frame)
            onVideoFrame?(pixelBuffer, ptsSeconds)
        } catch {
            // Phase 1: software decoded frames don't have CVPixelBuffer; we'll add
            // a CVPixelBuffer creation path via swscale in Phase 2.
        }

        var frameToFree: UnsafeMutablePointer<AVFrame>? = frame
        av_frame_free(&frameToFree)
    }

    private static var verbose: Bool { false }
}
#endif