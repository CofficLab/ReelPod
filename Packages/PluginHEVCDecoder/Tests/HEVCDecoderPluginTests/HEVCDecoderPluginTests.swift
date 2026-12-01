import XCTest
import AVFoundation
import CoreMedia
import ReelPodDomain
@testable import PluginHEVCDecoder

final class HEVCDecoderPluginTests: XCTestCase {

    /// Locate the Bluey test file. The path is overridden via the
    /// `REELPOD_TEST_VIDEO_PATH` environment variable when running tests.
    /// Falls back to a default path if the variable is not set.
    static let testVideoPath: String = {
        ProcessInfo.processInfo.environment["REELPOD_TEST_VIDEO_PATH"]
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Downloads/Bluey.S01E01.2018..mp4")
                .path
    }()

    /// Sanity check: FFmpegContext singleton identity.
    func testFFmpegContextSingleton() {
        let a = FFmpegContext.shared
        let b = FFmpegContext.shared
        XCTAssertTrue(a === b)
    }

    /// Sanity check: HardwareDecodeCapabilities singleton.
    func testHardwareDecodeCapabilitiesInit() {
        let caps = HardwareDecodeCapabilities.shared
        XCTAssertNotNil(caps)
    }

    /// Diagnoses HEVCVideoPlayer's "noVideoTrack" failure: directly opens the
    /// test video with AVURLAsset and checks what loadTracks returns.
    /// This test is the source of truth for the "videoTracks.first is nil but
    /// videoTracks.count == 1" mystery.
    func testAVAssetTrackLoadingFromBlueyFile() async throws {
        let url = URL(fileURLWithPath: Self.testVideoPath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("Test video not available at \(url.path)")
        }
        print("==== TEST: Loading \(url.path) ====")

        // iCloud security-scoped resource: must be acquired in the test process
        // for the file to be readable.
        let needsScoped = url.startAccessingSecurityScopedResource()
        defer {
            if needsScoped {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let asset = AVURLAsset(url: url)

        // Step 1: load duration
        let duration: CMTime = try await asset.load(.duration)
        print("==== TEST: duration = \(duration.seconds) seconds ====")
        XCTAssertGreaterThan(duration.seconds, 0, "Duration must be > 0")

        // Step 2: load video tracks
        let videoTracksOpt: [AVAssetTrack]? = try await asset.loadTracks(withMediaType: .video)
        print("==== TEST: videoTracksOpt = \(String(describing: videoTracksOpt)) ====")
        XCTAssertNotNil(videoTracksOpt, "loadTracks returned nil — asset may be invalid")
        XCTAssertGreaterThan(videoTracksOpt?.count ?? 0, 0, "loadTracks returned empty array — no video tracks in HEVC file")
        let videoTracks = videoTracksOpt!
        print("==== TEST: videoTracks.count = \(videoTracks.count) ====")
        for (i, track) in videoTracks.enumerated() {
            print("==== TEST:   track[\(i)]: id=\(track.trackID) enabled=\(track.isEnabled) ====")
        }

        // Step 3: load format descriptions
        let videoTrack = videoTracks[0]
        let formatDescriptions: [CMFormatDescription] = try await videoTrack.load(.formatDescriptions)
        XCTAssertGreaterThan(formatDescriptions.count, 0, "video track has no format descriptions")
        for (i, desc) in formatDescriptions.enumerated() {
            let subtype = CMFormatDescriptionGetMediaSubType(desc)
            let fourCC = String(format: "%c%c%c%c", (subtype >> 24) & 0xFF, (subtype >> 16) & 0xFF, (subtype >> 8) & 0xFF, subtype & 0xFF)
            print("==== TEST:   format[\(i)]: FourCC=\(fourCC) ====")
        }

        // Step 4: simulate the EXACT path HEVCVideoPlayer.setupReader takes
        let videoTracks2: [AVAssetTrack] = try await asset.loadTracks(withMediaType: .video)
        print("==== TEST: second loadTracks call: count=\(videoTracks2.count), first is nil? \(videoTracks2.first == nil) ====")

        XCTAssertNotNil(videoTracks2.first, "videoTracks.first should not be nil when count > 0")
    }

    /// Diagnoses setupReader directly by inspecting the loadTracks result.
    /// This is the critical diagnostic: confirms the "count=1 but first=nil" mystery.
    func testAVAssetLoadTracksRaw() async throws {
        let url = URL(fileURLWithPath: Self.testVideoPath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("Test video not available at \(url.path)")
        }

        // Acquire security-scoped resource (iCloud files need this)
        let needsScoped = url.startAccessingSecurityScopedResource()
        defer { if needsScoped { url.stopAccessingSecurityScopedResource() } }

        let asset = AVURLAsset(url: url)

        // What the function returns (single optional)
        let opt: [AVAssetTrack]? = try? await asset.loadTracks(withMediaType: .video)
        print("==== TEST: loadTracks returned: opt=\(opt.map { "[\($0.count) tracks]" } ?? "nil") ====")
        XCTAssertNotNil(opt, "loadTracks returned nil")

        if let tracks = opt {
            print("==== TEST: track 0: \(tracks.first?.trackID ?? -1) ====")
            for (i, t) in tracks.enumerated() {
                print("==== TEST:   [\(i)] trackID=\(t.trackID) ====")
            }
            XCTAssertGreaterThan(tracks.count, 0, "loadTracks returned empty array")
        }
    }

    /// Diagnoses what HEVCVideoPlayer does at each step
    func testHEVCVideoPlayerStepByStep() async throws {
        let url = URL(fileURLWithPath: Self.testVideoPath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("Test video not available at \(url.path)")
        }

        // Acquire scope BEFORE creating the player
        let needsScoped = url.startAccessingSecurityScopedResource()
        defer { if needsScoped { url.stopAccessingSecurityScopedResource() } }

        let player = HEVCVideoPlayer()
        player.play(url: url)

        // Poll for state change
        for _ in 0..<100 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            if player.playerState != .idle && player.playerState != .loading {
                break
            }
        }

        let finalState = player.playerState
        let finalError = player.playerError
        print("==== TEST: HEVCVideoPlayer final state: \(finalState) ====")
        print("==== TEST: HEVCVideoPlayer error: \(finalError ?? "none") ====")
    }
}