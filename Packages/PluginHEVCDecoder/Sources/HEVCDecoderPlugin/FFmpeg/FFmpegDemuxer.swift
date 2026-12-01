#if os(macOS)
import Foundation
import FFmpegC
import os

/// Wraps `AVFormatContext` for demuxing a media file.
///
/// Owns the format context lifecycle (open/seek/read/close). Returns one packet at a time
/// via `readPacket()`. Caller is responsible for `av_packet_free()` on the returned packet.
public final class FFmpegDemuxer {

    public enum DemuxerError: Error, CustomStringConvertible {
        case openFailed(code: Int32, message: String)
        case noStreamsFound
        case seekFailed(Int32)
        case readFailed(Int32)

        public var description: String {
            switch self {
            case .openFailed(let code, let message):
                return "FFmpeg open failed (\(code)): \(message)"
            case .noStreamsFound:
                return "No streams found in media file"
            case .seekFailed(let code):
                return "FFmpeg seek failed (\(code))"
            case .readFailed(let code):
                return "FFmpeg read failed (\(code))"
            }
        }
    }

    public struct StreamInfo {
        public let index: Int32
        public let codecId: AVCodecID
        public let codecType: AVMediaType
        public let codecName: String
        public let width: Int32
        public let height: Int32
        public let sampleAspectRatio: AVRational
        public let frameRate: AVRational
        public let timeBase: AVRational
        public let duration: Int64
        public let isHEVC: Bool

        var isVideo: Bool { codecType == AVMEDIA_TYPE_VIDEO }
        var isAudio: Bool { codecType == AVMEDIA_TYPE_AUDIO }
    }

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "demuxer")
    private var formatContext: UnsafeMutablePointer<AVFormatContext>?
    private var streams: [StreamInfo] = []
    private var videoStreamIndex: Int32 = -1
    private var audioStreamIndex: Int32 = -1
    private var openedURL: URL?
    private var scanDurationUs: Int64 = 0

    public init() {}

    deinit {
        close()
    }

    public var isOpen: Bool { formatContext != nil }
    public var durationSeconds: Double {
        guard scanDurationUs > 0 else { return 0 }
        return Double(scanDurationUs) / Double(AV_TIME_BASE)
    }
    public var videoStream: StreamInfo? {
        guard videoStreamIndex >= 0, videoStreamIndex < Int32(streams.count) else { return nil }
        return streams[Int(videoStreamIndex)]
    }
    public var audioStream: StreamInfo? {
        guard audioStreamIndex >= 0, audioStreamIndex < Int32(streams.count) else { return nil }
        return streams[Int(audioStreamIndex)]
    }

    /// Exposed for the player to pass `codecpar` to the decoder.
    public var contextForTesting: UnsafeMutablePointer<AVFormatContext>? { formatContext }

    /// Open a media file and probe its streams.
    /// - Throws: `DemuxerError` on failure.
    public func open(url: URL) throws {
        close()
        FFmpegContext.shared.initialize()

        let path = url.path
        var ctx: UnsafeMutablePointer<AVFormatContext>?
        var ret = avformat_open_input(&ctx, path, nil, nil)
        if ret < 0 {
            log.error("avformat_open_input failed: \(self.avErrorString(ret))")
            throw DemuxerError.openFailed(code: ret, message: avErrorString(ret))
        }
        formatContext = ctx
        openedURL = url

        // Probe streams
        ret = avformat_find_stream_info(ctx, nil)
        if ret < 0 {
            log.error("avformat_find_stream_info failed: \(self.avErrorString(ret))")
            close()
            throw DemuxerError.openFailed(code: ret, message: "find_stream_info: \(avErrorString(ret))")
        }

        scanDurationUs = ctx!.pointee.duration
        parseStreams(ctx!)

        if streams.isEmpty {
            log.error("Opened \(url.lastPathComponent) but no streams detected")
            throw DemuxerError.noStreamsFound
        }

        log.info("Opened \(url.lastPathComponent): \(self.streams.count) streams, duration=\(self.durationSeconds)s")
    }

    /// Read one packet. Returns nil on EOF or error.
/// Caller must free the returned packet with `av_packet_free(&packet)`.
    public func readPacket() throws -> UnsafeMutablePointer<AVPacket>? {
        guard let ctx = formatContext else { return nil }

        var packet: UnsafeMutablePointer<AVPacket>? = av_packet_alloc()
        guard let packetNonNil = packet else { return nil }

        let ret = av_read_frame(ctx, packetNonNil)
        if ret < 0 {
            // AVERROR_EOF = -75 (FFmpeg constant)
            if ret == -75 {
                av_packet_free(&packet)
                return nil
            }
            av_packet_free(&packet)
            throw DemuxerError.readFailed(ret)
        }
        return packetNonNil
    }

    /// Seek to a time (seconds).
    public func seek(toSeconds seconds: Double) throws {
        guard let ctx = formatContext else { return }
        let timestamp = Int64(seconds * Double(AV_TIME_BASE))
        let ret = avformat_seek_file(ctx, -1, Int64.min, timestamp, Int64.max, AVSEEK_FLAG_BACKWARD)
        if ret < 0 {
            throw DemuxerError.seekFailed(ret)
        }
    }

    /// Close the file and release the format context.
    public func close() {
        if formatContext != nil {
            var ctx = formatContext
            avformat_close_input(&ctx)
            formatContext = nil
        }
        streams = []
        videoStreamIndex = -1
        audioStreamIndex = -1
        scanDurationUs = 0
        openedURL = nil
    }

    // MARK: - Private

    private func parseStreams(_ ctx: UnsafeMutablePointer<AVFormatContext>) {
        streams = []
        videoStreamIndex = -1
        audioStreamIndex = -1

        let count = Int(ctx.pointee.nb_streams)
        for i in 0..<count {
            guard let streamPtr = ctx.pointee.streams?[i] else { continue }
            let stream = streamPtr.pointee
            guard let codecParPtr = stream.codecpar else { continue }
            let codecPar = codecParPtr.pointee
            guard let codecPtr = avcodec_find_decoder(codecPar.codec_id) else {
                log.info("Stream \(i): no decoder for codec_id=\(codecPar.codec_id.rawValue)")
                continue
            }
            let codec = codecPtr.pointee
            let codecName = String(cString: codec.name)
            let isHEVC = (codecPar.codec_id == AV_CODEC_ID_HEVC)

            var info = StreamInfo(
                index: Int32(i),
                codecId: codecPar.codec_id,
                codecType: codecPar.codec_type,
                codecName: codecName,
                width: codecPar.width,
                height: codecPar.height,
                sampleAspectRatio: codecPar.sample_aspect_ratio,
                frameRate: stream.avg_frame_rate,
                timeBase: stream.time_base,
                duration: stream.duration,
                isHEVC: isHEVC
            )

            if codecPar.codec_type == AVMEDIA_TYPE_VIDEO && videoStreamIndex < 0 {
                videoStreamIndex = Int32(i)
            } else if codecPar.codec_type == AVMEDIA_TYPE_AUDIO && audioStreamIndex < 0 {
                audioStreamIndex = Int32(i)
            }

            streams.append(info)
        }

        if videoStreamIndex < 0 && audioStreamIndex < 0 {
            log.warning("No usable streams found")
        }
    }

    private func avErrorString(_ code: Int32) -> String {
        var buffer = [CChar](repeating: 0, count: 256)
        av_strerror(code, &buffer, buffer.count)
        return String(cString: buffer)
    }
}
#endif