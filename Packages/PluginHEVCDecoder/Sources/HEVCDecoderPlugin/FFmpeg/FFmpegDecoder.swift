#if os(macOS)
import Foundation
import FFmpegC
import Darwin
import os
import CoreVideo

// AVERROR(EAGAIN) on Darwin = -(EAGAIN) = -35 (Linux is -11)
// FFmpeg's AVERROR_EOF = -75 (defined in FFmpeg's libavutil/errno.h)
// We hardcode these to avoid Swift import issues with C macros.
private let kFFmpegEAGAIN: Int32 = -35
private let kFFmpegEOF: Int32 = -75

/// Wraps `AVCodecContext` for decoding one stream.
///
/// Supports both software decode (Phase 1) and VideoToolbox hwaccel (Phase 1.4+).
/// Calls `avcodec_send_packet` / `avcodec_receive_frame` in a loop until EAGAIN/EOF.
public final class FFmpegDecoder {

    public enum DecoderError: Error, CustomStringConvertible {
        case codecNotFound(AVCodecID)
        case allocContextFailed
        case openCodecFailed(Int32, String)
        case copyParametersFailed(Int32)
        case hwaccelInitFailed(Int32, String)
        case sendPacketFailed(Int32, String)
        case receiveFrameFailed(Int32, String)

        public var description: String {
            switch self {
            case .codecNotFound(let id):
                return "Codec not found for id=\(id)"
            case .allocContextFailed:
                return "Failed to allocate AVCodecContext"
            case .openCodecFailed(let code, let msg):
                return "Failed to open codec (\(code)): \(msg)"
            case .copyParametersFailed(let code):
                return "Failed to copy codec parameters (\(code))"
            case .hwaccelInitFailed(let code, let msg):
                return "Hardware accelerator init failed (\(code)): \(msg)"
            case .sendPacketFailed(let code, let msg):
                return "avcodec_send_packet failed (\(code)): \(msg)"
            case .receiveFrameFailed(let code, let msg):
                return "avcodec_receive_frame failed (\(code)): \(msg)"
            }
        }
    }

    public enum AccelMode {
        case software
        case videotoolbox
    }

    public struct DecoderConfiguration {
        public let codecId: AVCodecID
        public let codecParameters: UnsafePointer<AVCodecParameters>
        public let accelMode: AccelMode
    }

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "decoder")
    private var codecContext: UnsafeMutablePointer<AVCodecContext>?
    private var hwDeviceContext: UnsafeMutablePointer<AVBufferRef>?
    private var mode: AccelMode = .software
    private(set) public var pixelFormat: AVPixelFormat = AV_PIX_FMT_NONE

    public init() {}

    deinit {
        close()
    }

    public var isOpen: Bool { codecContext != nil }

    /// Open a decoder for the given codec ID and parameters.
    public func open(configuration: DecoderConfiguration) throws {
        close()
        FFmpegContext.shared.initialize()

        // Find the codec
        guard let codecPtr = avcodec_find_decoder(configuration.codecId) else {
            throw DecoderError.codecNotFound(configuration.codecId)
        }
        let codec = codecPtr.pointee

        // Allocate context
        var ctx: UnsafeMutablePointer<AVCodecContext>? = avcodec_alloc_context3(codecPtr)
        guard let ctxNonNil = ctx else {
            throw DecoderError.allocContextFailed
        }

        // Copy codec parameters from the stream
        let ret = avcodec_parameters_to_context(ctxNonNil, configuration.codecParameters)
        if ret < 0 {
            avcodec_free_context(&ctx)
            throw DecoderError.copyParametersFailed(ret)
        }

        // Set up hardware acceleration if requested
        switch configuration.accelMode {
        case .videotoolbox:
            // FFmpeg 5+ requires an explicit hw_device_ctx for VideoToolbox hwaccel —
            // setting only get_format is not enough.
            var hwDeviceOpt: UnsafeMutablePointer<AVBufferRef>? = nil
            let hwRet = av_hwdevice_ctx_create(&hwDeviceOpt, AV_HWDEVICE_TYPE_VIDEOTOOLBOX, nil, nil, 0)
            if hwRet < 0 || hwDeviceOpt == nil {
                log.error("av_hwdevice_ctx_create(VideoToolbox) failed: \(self.errorString(hwRet))")
                throw DecoderError.hwaccelInitFailed(hwRet, errorString(hwRet))
            }
            // hw_device_ctx field on AVCodecContext is AVBufferRef*
            ctxNonNil.pointee.hw_device_ctx = hwDeviceOpt
            // Pre-set pix_fmt to AV_PIX_FMT_VIDEOTOOLBOX; this is what get_format will return
            ctxNonNil.pointee.pix_fmt = AV_PIX_FMT_VIDEOTOOLBOX
            ctxNonNil.pointee.get_format = FFmpegDecoder.videotoolboxGetFormat
            // extra_hw_frames = 64 (FFmpeg CLI default). Lower values may cause
            // 'Could not find ref with POC N' errors on HEVC streams with
            // multiple reference frames because VideoToolbox doesn't have
            // enough HW frame slots to keep the reference pool intact.
            ctxNonNil.pointee.extra_hw_frames = 64
            hwDeviceContext = hwDeviceOpt
            mode = .videotoolbox
            log.info("VideoToolbox hw_device_ctx created (extra_hw_frames=64)")
        case .software:
            mode = .software
        }

        // Open the codec
        let openRet = avcodec_open2(ctxNonNil, codecPtr, nil)
        if openRet < 0 {
            log.error("avcodec_open2 failed: \(self.errorString(openRet)) — ctx dump: codec_id=\(ctxNonNil.pointee.codec_id.rawValue) pix_fmt=\(ctxNonNil.pointee.pix_fmt.rawValue) hw_device_ctx=\(ctxNonNil.pointee.hw_device_ctx != nil ? "set" : "nil")")
            avcodec_free_context(&ctx)
            throw DecoderError.openCodecFailed(openRet, errorString(openRet))
        }

        codecContext = ctxNonNil
        pixelFormat = ctxNonNil.pointee.pix_fmt
        log.info("Opened decoder: codec=\(String(cString: codec.name)) mode=\(self.mode == .videotoolbox ? "videotoolbox" : "software") pix_fmt=\(self.pixelFormat.rawValue)")
    }

    /// Send a packet to the decoder and receive any available frame.
    /// Returns nil if no frame is ready yet (EAGAIN). Throws on hard errors.
    public func decode(packet: UnsafePointer<AVPacket>?) throws -> UnsafeMutablePointer<AVFrame>? {
        guard let ctx = codecContext else { return nil }

        // Send packet (nil flushes the decoder)
        let sendRet = avcodec_send_packet(ctx, packet)
        // AVERROR(EAGAIN) on Darwin = -35 (NOT -11 as on Linux). FFmpeg returns
        // this when the decoder needs more packets before producing a frame.
        if sendRet < 0 && sendRet != kFFmpegEAGAIN {
            log.error("avcodec_send_packet failed: \(self.errorString(sendRet)) (codec=\(ctx.pointee.codec_id.rawValue))")
            throw DecoderError.sendPacketFailed(sendRet, errorString(sendRet))
        }

        // Receive one frame
        var frame: UnsafeMutablePointer<AVFrame>? = av_frame_alloc()
        guard let frameNonNil = frame else { return nil }

        let recvRet = avcodec_receive_frame(ctx, frameNonNil)
        // AVERROR(EAGAIN) on Darwin = -35. AVERROR_EOF = -75.
        if recvRet == kFFmpegEAGAIN || recvRet == kFFmpegEOF {
            av_frame_free(&frame)
            return nil
        }
        if recvRet < 0 {
            av_frame_free(&frame)
            throw DecoderError.receiveFrameFailed(recvRet, errorString(recvRet))
        }

        return frameNonNil
    }

    /// Send a flush packet (nil) to drain the decoder.
    public func flush() throws {
        guard let ctx = codecContext else { return }
        // avcodec_send_packet with NULL flushes the decoder
        let ret = avcodec_send_packet(ctx, nil)
        // AVERROR_EOF = -75 (FFmpeg-defined constant; acceptable on flush)
        if ret < 0 && ret != kFFmpegEOF {
            throw DecoderError.sendPacketFailed(ret, errorString(ret))
        }
    }

    /// Close the decoder and release resources.
/// Note: hw_device_ctx is owned by AVCodecContext and released via avcodec_free_context,
/// so we don't unref it separately here.
    public func close() {
        if codecContext != nil {
            var ctx = codecContext
            avcodec_free_context(&ctx)
            codecContext = nil
        }
        hwDeviceContext = nil
    }

    // MARK: - Private

/// get_format callback: prefer AV_PIX_FMT_VIDEOTOOLBOX when hwaccel is enabled.
/// FFmpeg invokes this to ask which pixel format the decoder should produce.
    private static let videotoolboxGetFormat: @convention(c) (UnsafeMutablePointer<AVCodecContext>?, UnsafePointer<AVPixelFormat>?) -> AVPixelFormat = { ctx, fmt in
        guard let ctx = ctx, let fmt = fmt else { return AV_PIX_FMT_NONE }
        // Iterate through the format list (null-terminated)
        var i = 0
        while fmt[i] != AV_PIX_FMT_NONE {
            if fmt[i] == AV_PIX_FMT_VIDEOTOOLBOX {
                return AV_PIX_FMT_VIDEOTOOLBOX
            }
            i += 1
        }
        // Fallback to first format
        return fmt[0]
    }

    private func errorString(_ code: Int32) -> String {
        var buffer = [CChar](repeating: 0, count: 256)
        av_strerror(code, &buffer, buffer.count)
        return String(cString: buffer)
    }
}
#endif