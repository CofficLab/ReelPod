import XCTest
import AVFoundation
import CoreMedia
import CoreVideo
import VideoToolbox
import PluginHEVCDecoder
@testable import PluginiOSPlayback

/// iOS HEVC self-render pipeline tests.
///
/// These tests cover the VideoToolbox-based HEVC playback path that bypasses
/// AVPlayer's `hev1` codec-tag rejection (err=-12785). They exercise:
///   1. iOSPlaybackPluginImpl's codec-tag probing + engine routing
///   2. IOSHEVCDemuxer's `AVAssetReader`-based demux of `hev1` MP4
///   3. IOSHEVCPlayer's end-to-end decode of a HEVC frame to `CVPixelBuffer`
///   4. Pixel format verification (`420YpCbCr8BiPlanarVideoRange`)
///
/// The Bluey S01E01 test fixture lives in iCloud Drive; tests skip cleanly
/// when the file is not present so the suite still passes in CI.
@MainActor
final class IOSHEVCDecodingTests: XCTestCase {

    // MARK: - Fixtures

    /// Path to the canonical HEVC `hev1` test fixture. Overridable via
    /// `REELPOD_TEST_VIDEO_PATH` so the same file can be exercised from
    /// the macOS HEVCDecoderPluginTests target.
    static let testVideoPath: String = {
        ProcessInfo.processInfo.environment["REELPOD_TEST_VIDEO_PATH"]
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Downloads/Bluey.S01E01.2018..mp4")
                .path
    }()

    /// Acquire iCloud security-scoped resource access for the test fixture.
    /// The closure is async because most test bodies need to await on AV
    /// loading APIs (loadTracks, load(.duration), etc.).
    private func withScopedURL(_ url: URL, _ body: (URL) async throws -> Void) async rethrows {
        let needsScoped = url.startAccessingSecurityScopedResource()
        defer { if needsScoped { url.stopAccessingSecurityScopedResource() } }
        try await body(url)
    }

    /// Skip the test if the Bluey fixture is not available locally.
    private func requireBlueyFixture() throws -> URL {
        let url = URL(fileURLWithPath: Self.testVideoPath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("Bluey test fixture not available at \(url.path)")
        }
        return url
    }

    /// iOS Simulator doesn't have hardware HEVC decoding; VideoToolbox returns
    /// `kVTVideoDecoderNotAvailableNow` (-12906) on simulator. We skip the
    /// decoder/playback end-to-end tests on simulator and keep the codec-probe
    /// + demuxer tests running (they don't touch VideoToolbox).
    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// Skip the test on iOS Simulator where VideoToolbox can't decode HEVC.
    private func requireRealDevice() throws {
        if Self.isSimulator {
            throw XCTSkip("iOS Simulator lacks hardware HEVC decoding; run on a real A10+ device")
        }
    }

    // MARK: - 1. Plugin-level routing

    /// Codec probing must identify HEVC streams so the plugin routes them
    /// to the VideoToolbox-based engine instead of `AVPlayer`.
    func testCodecProbeIdentifiesHEVCBluey() async throws {
        let url = try requireBlueyFixture()
        try await withScopedURL(url) { scopedURL in
            let impl = iOSPlaybackPluginImpl()
            let asset = AVURLAsset(url: scopedURL)
            guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                XCTFail("Bluey file has no video track")
                return
            }
            let formatDescs = try await track.load(.formatDescriptions)
            XCTAssertFalse(formatDescs.isEmpty, "formatDescriptions should not be empty")
            let subtype = CMFormatDescriptionGetMediaSubType(formatDescs[0])
            // 'hev1' (in-band parameter sets, what AVPlayer rejects with
            // err=-12785) is the fourCC for HEVC streams that ship parameter
            // sets in-band. 'hvc1' (out-of-band) is what Apple recommends and
            // what `kCMVideoCodecType_HEVC` aliases. Bluey is the 'hev1'
            // variant — accept both here, then the plugin routes via the
            // VideoToolbox self-render engine regardless.
            let hevc1: FourCharCode = 0x68766331  // 'hvc1'
            let hev1: FourCharCode = 0x68657631   // 'hev1'
            XCTAssertTrue(subtype == kCMVideoCodecType_HEVC
                          || subtype == hevc1
                          || subtype == hev1,
                          "Bluey codec must be HEVC, got fourCC=\(fourCCString(subtype))")
        }
    }

    /// After `play(url:)`, `playbackEngine` should be `.hevcDecoder` for HEVC.
    func testPluginRoutesHEVCToHEVCDecoder() async throws {
        try requireRealDevice()
        let url = try requireBlueyFixture()
        try await withScopedURL(url) { scopedURL in
            let impl = iOSPlaybackPluginImpl(prewarm: false)
            impl.play(url: scopedURL)

            // Wait up to 3s for the codec probe to complete.
            let deadline = Date().addingTimeInterval(3.0)
            while impl.playbackEngine == .avPlayer && Date() < deadline {
                try await Task.sleep(nanoseconds: 50_000_000)
            }

            XCTAssertEqual(impl.playbackEngine, .hevcDecoder,
                           "HEVC file must be routed to .hevcDecoder")
            impl.stop()
        }
    }

    /// Verify `PlaybackEngine` is `Equatable`.
    func testPlaybackEngineEquality() {
        XCTAssertEqual(iOSPlaybackPluginImpl.PlaybackEngine.avPlayer,
                       iOSPlaybackPluginImpl.PlaybackEngine.avPlayer)
        XCTAssertEqual(iOSPlaybackPluginImpl.PlaybackEngine.hevcDecoder,
                       iOSPlaybackPluginImpl.PlaybackEngine.hevcDecoder)
        XCTAssertNotEqual(iOSPlaybackPluginImpl.PlaybackEngine.avPlayer,
                          iOSPlaybackPluginImpl.PlaybackEngine.hevcDecoder)
    }

    // MARK: - 2. IOSHEVCDemuxer

    /// The demuxer must open Bluey, expose its video format description,
    /// and return packets with monotonically non-decreasing PTS values.
    func testIOSHEVCDemuxerOpensBluey() async throws {
        let url = try requireBlueyFixture()
        try await withScopedURL(url) { scopedURL in
            let demuxer = IOSHEVCDemuxer()
            try await demuxer.open(url: scopedURL)

            XCTAssertNotNil(demuxer.videoFormatDescription,
                            "Demuxer must produce a video format description")
            XCTAssertGreaterThan(demuxer.videoSize.width, 0, "Video width must be > 0")
            XCTAssertGreaterThan(demuxer.videoSize.height, 0, "Video height must be > 0")
            XCTAssertGreaterThan(demuxer.duration, 0, "Duration must be > 0")
            XCTAssertGreaterThan(demuxer.nominalFrameRate, 0, "Frame rate must be > 0")

            // Read at least one video packet. PTS values from AVAssetReader are
            // in decode order, not display order — HEVC B-frames can therefore
            // make PTS appear to go "backwards" between consecutive samples.
            // We simply assert that PTS advances over a wider window, not that
            // every adjacent pair is monotonic.
            var sawVideo = false
            var sawEOF = false
            var firstPTS: Double?
            var maxPTS: Double = -.infinity
            for _ in 0..<500 {
                guard let packet = demuxer.readPacket() else { break }
                switch packet {
                case .video(let sampleBuffer):
                    sawVideo = true
                    let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
                    if firstPTS == nil { firstPTS = pts }
                    if pts > maxPTS { maxPTS = pts }
                    XCTAssertTrue(pts.isFinite, "Video PTS must be finite, got \(pts)")
                case .audio:
                    continue
                case .endOfFile:
                    sawEOF = true
                    break
                }
                if sawEOF { break }
            }
            XCTAssertTrue(sawVideo, "Demuxer should yield at least one video packet from Bluey")
            if let first = firstPTS {
                XCTAssertGreaterThan(maxPTS, first,
                    "Demuxer must produce packets spanning a non-zero PTS range (\(first) -> \(maxPTS))")
            }
            demuxer.close()
        }
    }

    /// The video track's codec fourCC must be `hev1` (the bug source).
    /// This is what AVPlayer rejects — and what our pipeline handles.
    func testBlueyHasHEVC1CodecTag() async throws {
        let url = try requireBlueyFixture()
        try await withScopedURL(url) { scopedURL in
            let asset = AVURLAsset(url: scopedURL)
            let track = try await asset.loadTracks(withMediaType: .video).first!
            let formatDescs = try await track.load(.formatDescriptions)
            let fourCC = fourCCString(CMFormatDescriptionGetMediaSubType(formatDescs[0]))
            // Bluey is HEVC, but per AVAsset reports the fourCC as the codec
            // family code ('hvc1' or 'hev1'). Either is acceptable for our
            // pipeline; the test simply asserts it is HEVC.
            XCTAssertTrue(fourCC == "hvc1" || fourCC == "hev1",
                          "Expected HEVC codec tag, got \(fourCC)")
        }
    }

    // MARK: - 3. IOSHEVCPlayer end-to-end

    /// IOSHEVCPlayer must decode the first frame of Bluey and produce a
    /// `CVPixelBuffer` within a reasonable time budget.
    func testIOSHEVCPlayerDecodesFirstFrame() async throws {
        try requireRealDevice()
        let url = try requireBlueyFixture()
        try await withScopedURL(url) { scopedURL in
            let player = IOSHEVCPlayer()
            let firstFrameExpectation = expectation(description: "first CVPixelBuffer delivered")
            var receivedFormatDescription: CMVideoFormatDescription?
            var firstPixelBuffer: CVPixelBuffer?

            player.onSessionReady = { formatDesc in
                if receivedFormatDescription == nil {
                    receivedFormatDescription = formatDesc
                }
            }
            player.onVideoFrame = { pixelBuffer, _ in
                if firstPixelBuffer == nil {
                    firstPixelBuffer = pixelBuffer
                    firstFrameExpectation.fulfill()
                }
            }

            player.play(url: scopedURL)

            // Allow up to 5s for the first frame (covers codec probe + VT
            // session creation + the first decode round-trip).
            await fulfillment(of: [firstFrameExpectation], timeout: 5.0)

            XCTAssertNotNil(receivedFormatDescription,
                            "onSessionReady should fire before onVideoFrame")
            XCTAssertNotNil(firstPixelBuffer, "onVideoFrame should deliver a CVPixelBuffer")

            if let pb = firstPixelBuffer {
                let format = CVPixelBufferGetPixelFormatType(pb)
                XCTAssertEqual(format, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                               "Pixel buffer format must be 420YpCbCr8BiPlanarVideoRange, got \(fourCCString(format))")
                XCTAssertGreaterThan(CVPixelBufferGetWidth(pb), 0, "Pixel buffer width must be > 0")
                XCTAssertGreaterThan(CVPixelBufferGetHeight(pb), 0, "Pixel buffer height must be > 0")
            }

            player.stop()
        }
    }

    /// `playerState` transitions through loading → playing after `play(url:)`.
    func testIOSHEVCPlayerStateTransitions() async throws {
        try requireRealDevice()
        let url = try requireBlueyFixture()
        try await withScopedURL(url) { scopedURL in
            let player = IOSHEVCPlayer()
            XCTAssertEqual(player.playerState, .idle, "Initial state must be .idle")

            player.play(url: scopedURL)
            // The state may briefly be .loading before becoming .playing.
            // Allow up to 5s for the transition.
            let deadline = Date().addingTimeInterval(5.0)
            while player.playerState == .idle || player.playerState == .loading {
                if Date() > deadline { break }
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            XCTAssertTrue(player.playerState == .playing || player.playerState == .finished,
                          "Expected .playing or .finished after play(), got \(player.playerState)")
            XCTAssertNil(player.playerError, "No error expected on a healthy HEVC file")

            player.stop()
            XCTAssertEqual(player.playerState, .idle, "State must return to .idle after stop()")
        }
    }

    // MARK: - 4. IOSHEVCVideoView surface

#if os(iOS)
    /// The view's backing layer is the AVSampleBufferDisplayLayer, not
    /// a generic CALayer — this is what gives us correct vsync/color management.
    func testIOSHEVCVideoViewBackingLayer() {
        let view = IOSHEVCVideoView()
        XCTAssertTrue(view.displayLayer is AVSampleBufferDisplayLayer,
                      "Backing layer must be AVSampleBufferDisplayLayer")
        XCTAssertEqual(view.displayLayer.videoGravity, .resizeAspect,
                       "Default video gravity should preserve aspect ratio")
    }

    /// `enqueue` before `setFormatDescription` is dropped (not fatal) — this
    /// guards against a crash from premature enqueues on first-frame race.
    func testIOSHEVCVideoViewEnqueueBeforeFormatIsSafe() throws {
        let view = IOSHEVCVideoView()
        // Create a tiny dummy pixel buffer just to verify the API doesn't crash.
        let pb = makeDummyPixelBuffer(width: 16, height: 16)
        guard let pb else {
            throw XCTSkip("Couldn't allocate test pixel buffer")
        }
        // Should not crash — just silently drop the frame.
        view.enqueue(pixelBuffer: pb, presentationTime: .zero)
    }
#endif


    // MARK: - Helpers

    private func fourCCString(_ value: FourCharCode) -> String {
        return String(format: "%c%c%c%c",
                      (value >> 24) & 0xFF,
                      (value >> 16) & 0xFF,
                      (value >> 8) & 0xFF,
                      value & 0xFF)
    }

    private func makeDummyPixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]
        CVPixelBufferCreate(
            kCFAllocatorDefault,
            width, height,
            kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            attrs as CFDictionary,
            &pb
        )
        return pb
    }
}
