import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

import AVFoundation

struct VideoPlaybackLoggerTests {
    @Test
    func assetLoadFailureClassifiesPermissionDeniedErrors() {
        let url = URL(filePath: "/repo/Private.mp4")
        let error = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)

        let entry = VideoPlaybackLogger.makeAssetLoadFailure(url: url, error: error)

        #expect(entry.kind == .permissionDenied)
        #expect(entry.url == url)
    }

    @Test
    func assetLoadFailureClassifiesOtherErrorsAsAssetLoadFailures() {
        let url = URL(filePath: "/repo/Broken.mp4")
        let error = NSError(domain: AVFoundationErrorDomain, code: -11800)

        let entry = VideoPlaybackLogger.makeAssetLoadFailure(url: url, error: error)

        #expect(entry.kind == VideoPlaybackErrorLog.Kind.assetLoadFailed)
    }

    @Test
    func decodeFailureUsesFallbackMessageWhenErrorIsMissing() {
        let entry = VideoPlaybackLogger.makeDecodeFailure(
            url: URL(filePath: "/repo/Decode.mp4"),
            error: nil
        )

        #expect(entry.kind == VideoPlaybackErrorLog.Kind.decodeFailed)
        #expect(entry.message.contains("Playback failed"))
    }

    @Test
    func unsupportedAssetLogUsesUnsupportedKind() {
        let entry = VideoPlaybackLogger.makeUnsupportedAsset(url: URL(filePath: "/repo/Unsupported.avi"))

        #expect(entry.kind == VideoPlaybackErrorLog.Kind.unsupportedAsset)
    }
}
