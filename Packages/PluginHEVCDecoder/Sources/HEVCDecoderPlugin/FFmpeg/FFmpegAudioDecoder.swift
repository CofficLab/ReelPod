#if os(macOS)
import Foundation
import FFmpegC
import Darwin
import os

// AVERROR(EAGAIN) on Darwin = -35 (NOT -11). AVERROR_EOF = -75.
private let kFFmpegEAGAIN: Int32 = -35
private let kFFmpegEOF: Int32 = -75

/// Wraps FFmpeg audio decoder. Decodes compressed audio packets (AAC, MP3, Opus, etc.)
/// to PCM frames suitable for `AVAudioEngine` playback.
///
/// Phase 2 work: integrate with AVAudioEngineOutput and resampling.
public final class FFmpegAudioDecoder {

    public enum AudioDecoderError: Error, CustomStringConvertible {
        case codecNotFound
        case openFailed(Int32, String)

        public var description: String {
            switch self {
            case .codecNotFound:
                return "Audio decoder not found"
            case .openFailed(let code, let msg):
                return "Failed to open audio decoder (\(code)): \(msg)"
            }
        }
    }

    public struct PCMFrame {
        public let sampleRate: Int32
        public let channels: Int32
        public let format: AVSampleFormat
        public let data: Data
        public let pts: Int64  // presentation timestamp in stream timebase
        public let duration: Int64
    }

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "audiodec")
    private var codecContext: UnsafeMutablePointer<AVCodecContext>?
    private var sampleRate: Int32 = 0
    private var channelLayout: Int64 = 0
    private var sampleFormat: AVSampleFormat = AV_SAMPLE_FMT_NONE

    public init() {}

    deinit {
        close()
    }

    public var isOpen: Bool { codecContext != nil }

    public func open(codecParameters: UnsafePointer<AVCodecParameters>) throws {
        close()
        FFmpegContext.shared.initialize()

        let codecId = codecParameters.pointee.codec_id
        guard let codecPtr = avcodec_find_decoder(codecId) else {
            throw AudioDecoderError.codecNotFound
        }
        let codec = codecPtr.pointee
        var ctx: UnsafeMutablePointer<AVCodecContext>? = avcodec_alloc_context3(codecPtr)
        guard let ctxNonNil = ctx else {
            throw AudioDecoderError.openFailed(-1, "alloc_context3 returned NULL")
        }
        let ret = avcodec_parameters_to_context(ctxNonNil, codecParameters)
        if ret < 0 {
            avcodec_free_context(&ctx)
            throw AudioDecoderError.openFailed(ret, "copy_params failed")
        }
        let openRet = avcodec_open2(ctxNonNil, codecPtr, nil)
        if openRet < 0 {
            avcodec_free_context(&ctx)
            throw AudioDecoderError.openFailed(openRet, "open2 failed")
        }
        codecContext = ctxNonNil
        sampleRate = ctxNonNil.pointee.sample_rate
        // FFmpeg 7 deprecated channel_layout (uint64) in favor of ch_layout (AVChannelLayout).
        // For Phase 1 we use the channels count from the AVChannelLayout's `nb_channels` field.
        let chCount = codecParameters.pointee.ch_layout.nb_channels
        channelLayout = chCount > 0 ? Int64(chCount) : 2
        sampleFormat = ctxNonNil.pointee.sample_fmt

        let codecName = String(cString: codec.name)
        log.info("Opened audio decoder: codec=\(codecName) rate=\(self.sampleRate) channels=\(self.channelLayout)")
    }

    public func decode(packet: UnsafePointer<AVPacket>?) throws -> [PCMFrame] {
        guard let ctx = codecContext else { return [] }

        let sendRet = avcodec_send_packet(ctx, packet)
        // AVERROR(EAGAIN) on Darwin = -35 (NOT -11).
        if sendRet < 0 && sendRet != kFFmpegEAGAIN {
            throw AudioDecoderError.openFailed(sendRet, "send_packet failed")
        }

        var frames: [PCMFrame] = []
        while true {
            var frame: UnsafeMutablePointer<AVFrame>? = av_frame_alloc()
            guard let frameNonNil = frame else { break }
            let recvRet = avcodec_receive_frame(ctx, frameNonNil)
            // AVERROR(EAGAIN) on Darwin = -35. AVERROR_EOF = -75.
            if recvRet == kFFmpegEAGAIN || recvRet == kFFmpegEOF {
                av_frame_free(&frame)
                break
            }
            if recvRet < 0 {
                av_frame_free(&frame)
                throw AudioDecoderError.openFailed(recvRet, "receive_frame failed")
            }

            // Convert the AVFrame's planar data into a contiguous Data blob.
            // We assume planar float/s16 interleaving is acceptable for Phase 1.
            // Phase 2 will resample to a canonical AVAudioEngine format.
            let data = copyFrameData(frameNonNil)
            let pts = frameNonNil.pointee.pts
            let duration = frameNonNil.pointee.duration
            let pcm = PCMFrame(
                sampleRate: sampleRate,
                channels: Int32(max(1, channelLayout)),
                format: sampleFormat,
                data: data,
                pts: pts,
                duration: duration
            )
            frames.append(pcm)
            av_frame_free(&frame)
        }
        return frames
    }

    public func flush() throws {
        guard let ctx = codecContext else { return }
        avcodec_send_packet(ctx, nil)
    }

    public func close() {
        if codecContext != nil {
            var ctx = codecContext
            avcodec_free_context(&ctx)
            codecContext = nil
        }
    }

    // MARK: - Private

    private func copyFrameData(_ frame: UnsafeMutablePointer<AVFrame>) -> Data {
        let nbSamples = Int(frame.pointee.nb_samples)
        let nbChannels = Int(max(1, channelLayout))
        let bytesPerSample = av_get_bytes_per_sample(sampleFormat)
        let totalBytes = nbSamples * nbChannels * Int(bytesPerSample)
        guard totalBytes > 0, let data0 = frame.pointee.data.0 else {
            return Data()
        }
        return Data(bytes: data0, count: totalBytes)
    }
}
#endif