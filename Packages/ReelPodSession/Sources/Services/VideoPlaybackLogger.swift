import ReelPodDomain
import Foundation
import OSLog

struct VideoPlaybackErrorLog: Equatable, Sendable {
    enum Kind: String, Sendable {
        case assetLoadFailed
        case decodeFailed
        case permissionDenied
        case unsupportedAsset
    }

    let kind: Kind
    let url: URL
    let message: String
}

struct VideoPlaybackLogger: Sendable {
    static let shared = VideoPlaybackLogger()

    private let logger = Logger(subsystem: "com.coffic.reelpod", category: "Playback")

    func log(_ entry: VideoPlaybackErrorLog) {
        logger.error("[\(entry.kind.rawValue, privacy: .public)] \(entry.url.lastPathComponent, privacy: .public): \(entry.message, privacy: .public)")
    }

    static func makeAssetLoadFailure(url: URL, error: Error) -> VideoPlaybackErrorLog {
        VideoPlaybackErrorLog(
            kind: error.isPermissionDenied ? .permissionDenied : .assetLoadFailed,
            url: url,
            message: error.localizedDescription
        )
    }

    static func makeDecodeFailure(url: URL, error: Error?) -> VideoPlaybackErrorLog {
        VideoPlaybackErrorLog(
            kind: .decodeFailed,
            url: url,
            message: error?.localizedDescription ?? "Playback failed while decoding or rendering this video."
        )
    }

    static func makeUnsupportedAsset(url: URL) -> VideoPlaybackErrorLog {
        VideoPlaybackErrorLog(
            kind: .unsupportedAsset,
            url: url,
            message: "AVFoundation reported this asset is not playable on this device."
        )
    }
}

private extension Error {
    var isPermissionDenied: Bool {
        let nsError = self as NSError
        if nsError.domain == NSCocoaErrorDomain,
           nsError.code == NSFileReadNoPermissionError {
            return true
        }

        if nsError.domain == NSPOSIXErrorDomain,
           nsError.code == EACCES || nsError.code == EPERM {
            return true
        }

        return false
    }
}
