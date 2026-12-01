#if os(macOS)
import Foundation
import FFmpegC
import os

/// Process-wide FFmpeg initialization.
///
/// Must be called once before any FFmpeg API. `avformat_network_init()` is required
/// even for file-only playback (FFmpeg internally uses network protocols).
public final class FFmpegContext: @unchecked Sendable {

    public static let shared = FFmpegContext()

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "ffmpeg")
    private(set) public var isInitialized = false
    private let lock = NSLock()

    private init() {}

    /// Initialize FFmpeg subsystems (network, codecs). Safe to call multiple times.
    public func initialize() {
        lock.lock()
        defer { lock.unlock() }

        guard !isInitialized else { return }
        isInitialized = true

        // In FFmpeg 5+, codecs are registered automatically — avcodec_register_all was removed.
        avformat_network_init()

        let version = avutil_version()
        let major = (version >> 16) & 0xFF
        let minor = (version >> 8) & 0xFF
        let micro = version & 0xFF
        log.info("FFmpeg initialized: libavutil \(major).\(minor).\(micro) (codecs registered, network init)")
    }

    deinit {
        if isInitialized {
            avformat_network_deinit()
        }
    }
}
#endif