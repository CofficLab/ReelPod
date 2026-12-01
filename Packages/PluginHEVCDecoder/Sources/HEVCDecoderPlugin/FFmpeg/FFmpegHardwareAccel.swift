#if os(macOS)
import Foundation
import FFmpegC
import CoreVideo
import os

/// Utilities for working with FFmpeg's VideoToolbox hwaccel frames.
///
/// When FFmpeg's VideoToolbox hwaccel produces a frame, the frame's data[0] is a
/// CVPixelBufferRef stored as a CVBufferRef in the AVBufferRef's opaque pointer.
/// This file extracts that CVPixelBuffer for use with Metal/CoreVideo rendering.
///
/// Reference: https://ffmpeg.org/doxygen/trunk/videotoolbox_8h.html
public enum FFmpegHardwareAccel {

    public enum AccelError: Error, CustomStringConvertible {
        case frameNotVideoToolbox(Int32)
        case noBufferRef
        case pixelBufferExtractionFailed
        case unsupportedPixelFormat

        public var description: String {
            switch self {
            case .frameNotVideoToolbox(let fmt):
                return "Frame is not in VideoToolbox pixel format (got \(fmt))"
            case .noBufferRef:
                return "AVFrame has no buffer references (data[0] is null)"
            case .pixelBufferExtractionFailed:
                return "Failed to extract CVPixelBuffer from AVFrame"
            case .unsupportedPixelFormat:
                return "Unsupported pixel format for hardware acceleration"
            }
        }
    }

    /// Extract the CVPixelBuffer from a VideoToolbox-decoded AVFrame.
    /// The caller retains ownership of the returned CVPixelBuffer (it's owned by FFmpeg).
    public static func extractPixelBuffer(from frame: UnsafePointer<AVFrame>) throws -> CVPixelBuffer {
        guard frame.pointee.format == AV_PIX_FMT_VIDEOTOOLBOX.rawValue else {
            throw AccelError.frameNotVideoToolbox(frame.pointee.format)
        }
        // AVFrame.buf is a fixed-size tuple of 8 optional AVBufferRef pointers.
        let buf0 = frame.pointee.buf.0
        guard let buf0 else {
            throw AccelError.noBufferRef
        }

        let opaque = av_buffer_get_opaque(buf0)
        guard let opaque else {
            throw AccelError.pixelBufferExtractionFailed
        }

        let pixelBuffer = opaque.load(as: CVPixelBuffer.self)
        guard pixelBuffer != nil else {
            throw AccelError.pixelBufferExtractionFailed
        }
        return pixelBuffer  // Implicitly bridged, no manual unref — FFmpeg owns it
    }

    /// Extract the underlying hardware frame format (e.g. NV12 for VideoToolbox output).
    /// Used to pick the right Metal shader for YUV→RGB conversion.
    public static func pixelFormat(from frame: UnsafePointer<AVFrame>) -> OSType {
        // Bridge the AVFrame to a CVPixelBuffer for type inspection.
        // Caller must ensure the frame is in VideoToolbox format.
        guard let pixelBuffer = try? extractPixelBuffer(from: frame) else {
            return 0
        }
        return CVPixelBufferGetPixelFormatType(pixelBuffer)
    }
}
#endif