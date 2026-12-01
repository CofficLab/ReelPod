import AVFoundation
import Combine
import CoreMedia
import PluginHEVCDecoder
import os
import ReelPodDomain
import KernelCore
import ProviderPlayback
import ProviderReelPod
import ReelPodSession
import ReelPodSuperLogKit
import SwiftUI

/// iOS-only playback plugin using AVPlayer for H.264/H.265 and the
/// VideoToolbox-based HEVC engine for streams AVPlayer rejects (`hev1` MP4).
///
/// ## Platform Strategy
///
/// - **H.264 / `hvc1` HEVC**: routed to `AVPlayer`. SwiftUI's `VideoPlayer`
///   renders these natively and gives us the system playback controls.
/// - **`hev1` HEVC** (e.g. Blu-ray remux): routed to `IOSHEVCPlayer`, which
///   uses `AVAssetReader` + `VTDecompressionSession` + `AVSampleBufferDisplayLayer`.
///   This bypasses the AVPlayer codec-tag rejection (err=-12785) by feeding
///   the raw HEVC bitstream directly to VideoToolbox.
@MainActor
public final class iOSPlaybackPluginImpl: SuperPlugin, PlaybackProviding, ContentProviding, SuperLog {
    public nonisolated static let emoji = "▶️"
    public nonisolated static let author = "PluginiOSPlayback"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.ios.playback")

    /// Which decoding engine drives playback for the current item. Mirrors
    /// `PlaybackPlugin.PlaybackEngine` on macOS so the same `iOSPlaybackContentView`
    /// can render both engines.
    public enum PlaybackEngine: Equatable {
        case avPlayer
        case hevcDecoder
    }

    // MARK: - SuperPlugin

    public nonisolated let id = "ios-playback"
    public nonisolated let order = 400
    public nonisolated let displayName = "Playback"
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(id: id, name: displayName, category: .core, policy: .required)
    }

    public convenience init() {
        // Delegate to the parameterised init so the Combine sinks that bridge
        // hevcPlayer state into this plugin's @Published properties get
        // registered. Calling `init(prewarm: true)` here is intentional — the
        // Factory builds with `iOSPlaybackPluginImpl()` (no args) and must hit
        // the same bridging path as the prewarm-aware overload.
        self.init(prewarm: true)
    }

    public func onBoot(kernel: KernelCoreContainer) throws {
        try kernel.registerProvider((any PlaybackProviding).self, self as any PlaybackProviding)
        _contributions = [ContentContribution(
            id: id,
            title: displayName,
            view: iOSPlaybackContentView(playback: self)
        )]
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        stop()
        _contributions.removeAll()
    }

    // MARK: - ContentProviding

    private var _contributions: [ContentContribution] = []

    public var contributions: [ContentContribution] { _contributions }

    // MARK: - PlaybackProviding

    @Published public private(set) var currentItem: VideoItem?
    @Published public private(set) var currentItemURL: URL?
    @Published public private(set) var playerState: PlaybackState = .idle
    @Published public private(set) var playerError: String?
    @Published public private(set) var downloadProgress: Double = 0
    @Published public private(set) var isPlaying = false
    @Published public private(set) var currentTime: TimeInterval = 0
    @Published public private(set) var duration: TimeInterval = 0
    @Published public var playbackRate: PlaybackRate = .normal
    @Published public private(set) var didFinishPlayback = false

    /// Active decoding engine for the current item. Updated by `play(url:)`
    /// after codec probing.
    @Published public private(set) var playbackEngine: PlaybackEngine = .avPlayer

    /// The AVPlayer instance used for H.264 and `hvc1` HEVC playback.
    public private(set) var player: AVPlayer?

    /// The IOSHEVCPlayer instance used for `hev1` (and other AVPlayer-rejected)
    /// HEVC playback. Always non-nil; the plugin owns the lifetime.
    public let hevcPlayer = IOSHEVCPlayer()

    private var playbackQueue: [URL] = []
    private var playbackQueueTitle: String?

    private var latestProgressPosition: TimeInterval = 0
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var rateObserver: NSKeyValueObservation?
    private var hevcCancellables = Set<AnyCancellable>()

    // MARK: - iCloud Download via NSFileCoordinator

    private var iCloudDownloadTask: Task<Void, Never>?
    private var currentDownloadID: UUID?
    private var pendingPlayURL: URL?

    // MARK: - Init

    public init(prewarm: Bool = true) {
        // Bridge IOSHEVCPlayer state into this plugin's published properties so
        // SwiftUI views (iOSPlaybackContentView) and the playback view-model
        // observe a single source of truth regardless of engine.
        hevcPlayer.$playerState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                if Self.verbose {
                    Self.logger.info("\(Self.t)hevcPlayer 播放器状态 → \(String(describing: state))")
                }
                self?.playerState = state
            }
            .store(in: &hevcCancellables)
        hevcPlayer.$playerError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] err in self?.playerError = err }
            .store(in: &hevcCancellables)
        hevcPlayer.$isPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] playing in self?.isPlaying = playing }
            .store(in: &hevcCancellables)
        hevcPlayer.$currentTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] t in self?.currentTime = t }
            .store(in: &hevcCancellables)
        hevcPlayer.$duration
            .receive(on: DispatchQueue.main)
            .sink { [weak self] d in self?.duration = d }
            .store(in: &hevcCancellables)

        // Fallback to AVPlayer when VideoToolbox (hardware + software) can't decode.
        hevcPlayer.onDecoderUnavailable = { [weak self] error in
            Task { @MainActor [weak self] in
                self?.fallbackToAVPlayerDueToVTFailure(error)
            }
        }
    }

    /// Called when both VT hardware and software decoding have failed.
    /// Re-routes the current URL through AVPlayer instead.
    private func fallbackToAVPlayerDueToVTFailure(_ error: Error) {
        guard let url = currentItemURL else { return }
        Self.logger.error("\(Self.t)VT decoder unavailable (\(error.localizedDescription)); falling back to AVPlayer")
        teardownActiveEngine()
        playbackEngine = .avPlayer
        configurePlayer(with: url)
        player?.play()
        playerState = .playing
    }

    // MARK: - Controls

    public func play(url: URL) {
        if Self.verbose {
            Self.logger.info("\(Self.t)播放: \(url.lastPathComponent)")
        }
        playbackQueue = []
        playbackQueueTitle = nil
        playerState = .loading
        playerError = nil
        let item = VideoItem(
            url: url,
            title: url.lastPathComponent,
            size: 0,
            modifiedAt: nil,
            duration: nil,
            mediaInfo: nil,
            subtitles: [],
            tags: [],
            rating: nil,
            availability: .available,
            progress: .empty,
            isFavorite: false
        )
        currentItem = item
        currentItemURL = url
        guard validateAndPrepareToPlay(url: url) else { return }

        Task { @MainActor in
            await selectEngineAndPlay(url: url)
        }
        isPlaying = true
        didFinishPlayback = false
    }

    /// Probe the file's video codec and route to the right engine.
    /// HEVC (`hev1`/`hvc1`) → IOSHEVCPlayer; everything else → AVPlayer.
    private func selectEngineAndPlay(url: URL) async {
        let probe = await probeVideoCodec(url: url)

        // Tear down the previously active engine's observers / session so the
        // new engine starts from a clean slate.
        teardownActiveEngine()

        switch probe {
        case .hevc(let fourCC):
            Self.logger.info("\(Self.t)Routing HEVC (\(fourCC)) through VideoToolbox self-render")
            playbackEngine = .hevcDecoder
            hevcPlayer.play(url: url)
        case .other(let fourCC):
            Self.logger.info("\(Self.t)Routing codec \(fourCC) through AVPlayer")
            playbackEngine = .avPlayer
            configurePlayer(with: url)
            player?.play()
            playerState = .playing
        case .none:
            // No readable video track found (shouldn't happen post-validation,
            // but defensively fall back to AVPlayer so we surface a clean error).
            Self.logger.error("\(Self.t)No video track found; falling back to AVPlayer")
            playbackEngine = .avPlayer
            configurePlayer(with: url)
            player?.play()
        }
    }

    private enum CodecProbe {
        case hevc(fourCC: String)  // hev1 / hvc1
        case other(fourCC: String)
        case none
    }

    /// Inspect the file's first video track and return its codec fourCC.
    /// Safe to call before the engine is up; uses a temporary `AVURLAsset`.
    private func probeVideoCodec(url: URL) async -> CodecProbe {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first else {
            return .none
        }
        guard let formatDescs = try? await track.load(.formatDescriptions), let desc = formatDescs.first else {
            return .none
        }
        let subtype = CMFormatDescriptionGetMediaSubType(desc)
        let fourCC = String(format: "%c%c%c%c",
                            (subtype >> 24) & 0xFF,
                            (subtype >> 16) & 0xFF,
                            (subtype >> 8) & 0xFF,
                            subtype & 0xFF)
        // 'hev1' (in-band parameter sets, the AVPlayer-rejecting variant) and
        // 'hvc1' (out-of-band parameter sets, what `kCMVideoCodecType_HEVC`
        // aliases) both need to route through VideoToolbox self-render. The
        // HEVCWithAlpha constant collides with HEVC per Apple's headers; both
        // variants are accepted here so any HEVC stream takes the VT path.
        let hev1: FourCharCode = 0x68657631  // 'hev1' raw fourCC
        if subtype == kCMVideoCodecType_HEVC
            || subtype == kCMVideoCodecType_HEVCWithAlpha
            || subtype == hev1 {
            return .hevc(fourCC: fourCC)
        }
        return .other(fourCC: fourCC)
    }

    private func teardownActiveEngine() {
        switch playbackEngine {
        case .avPlayer:
            player?.pause()
            removePlayerObservers()
            player = nil
        case .hevcDecoder:
            hevcPlayer.stop()
        }
    }

    /// Configure an AVPlayer for the given URL.
    private func configurePlayer(with url: URL) {
        removePlayerObservers()

        let asset = AVURLAsset(url: url)
        let playerItem = AVPlayerItem(asset: asset)
        player = AVPlayer(playerItem: playerItem)
        player?.automaticallyWaitsToMinimizeStalling = true

        // Observe playback state
        statusObserver = playerItem.observe(\.status) { [weak self] item, _ in
            DispatchQueue.main.async {
                switch item.status {
                case .readyToPlay:
                    if Self.verbose {
                        Self.logger.info("\(Self.t)播放器已就绪")
                    }
                    if let duration = item.asset.duration.seconds.isFinite ? item.asset.duration.seconds : nil {
                        self?.duration = duration
                        if Self.verbose {
                            Self.logger.info("\(Self.t)时长: \(duration, format: .fixed(precision: 1))秒")
                        }
                    }
                case .failed:
                    let msg = item.error?.localizedDescription ?? "未知"
                    self?.playerState = .failed(message: msg)
                    self?.playerError = msg
                    if Self.verbose {
                        Self.logger.error("\(Self.t)播放器失败: \(msg)")
                    }
                default:
                    break
                }
            }
        }

        rateObserver = player?.observe(\.rate) { [weak self] player, _ in
            DispatchQueue.main.async {
                self?.isPlaying = player.rate > 0
            }
        }

        timeObserver = player?.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: CMTimeScale(NSEC_PER_SEC)),
            queue: .main
        ) { [weak self] time in
            DispatchQueue.main.async {
                self?.currentTime = time.seconds
            }
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handlePlaybackEnded),
            name: .AVPlayerItemDidPlayToEndTime,
            object: playerItem
        )

        if Self.verbose {
            Self.logger.info("\(Self.t)已配置播放器: \(url.lastPathComponent)")
        }
    }

    @objc private func handlePlaybackEnded() {
        if Self.verbose {
            Self.logger.info("\(Self.t)播放结束")
        }
        playerState = .finished
        didFinishPlayback = true
        isPlaying = false

        if let item = currentItem {
            let progress = VideoPlaybackProgress(
                position: duration,
                duration: duration,
                playCount: item.progress.playCount + 1,
                lastPlayedAt: Date(),
                completedAt: Date()
            )
            saveProgress(progress, for: item)
        }

        if !playbackQueue.isEmpty {
            _ = selectNext()
        }
    }

    private func removePlayerObservers() {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
            timeObserver = nil
        }
        statusObserver?.invalidate()
        statusObserver = nil
        rateObserver?.invalidate()
        rateObserver = nil
        NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
    }

    public func pause() {
        switch playbackEngine {
        case .avPlayer:
            player?.pause()
            isPlaying = false
            playerState = .paused
        case .hevcDecoder:
            hevcPlayer.pause()
        }
    }

    public func resume() {
        switch playbackEngine {
        case .avPlayer:
            player?.play()
            isPlaying = true
            playerState = .playing
        case .hevcDecoder:
            hevcPlayer.resume()
        }
    }

    public func stop() {
        if Self.verbose {
            Self.logger.info("\(Self.t)停止")
        }
        cancelCurrentDownload()
        teardownActiveEngine()
        playbackQueue = []
        playbackQueueTitle = nil
        currentItem = nil
        currentItemURL = nil
        playerState = .idle
        playerError = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        didFinishPlayback = false
        playbackEngine = .avPlayer
    }

    public func seek(to time: TimeInterval) {
        switch playbackEngine {
        case .avPlayer:
            let cmTime = CMTime(seconds: max(0, time), preferredTimescale: CMTimeScale(NSEC_PER_SEC))
            player?.seek(to: cmTime)
            currentTime = time
        case .hevcDecoder:
            hevcPlayer.seek(to: time)
        }
    }

    public func playQueue(urls: [URL], title: String?, startingAt index: Int) {
        if Self.verbose {
            Self.logger.info("\(Self.t)播放列表: \(title ?? "无标题"), 起始索引: \(index)")
        }
        guard !urls.isEmpty else { return }
        let clampedIndex = max(0, min(index, urls.count - 1))
        playbackQueue = urls
        playbackQueueTitle = title

        let url = urls[clampedIndex]
        play(url: url)
    }

    // MARK: - Validation

    private enum ValidationError: CustomStringConvertible {
        case fileNotFound
        case fileIsDirectory
        case fileNotReadable
        case fileIsEmpty
        case unsupportedExtension(String)

        var description: String {
            switch self {
            case .fileNotFound: return "File not found"
            case .fileIsDirectory: return "Path is a directory"
            case .fileNotReadable: return "File not readable"
            case .fileIsEmpty: return "File is empty"
            case .unsupportedExtension(let ext): return "Unsupported file type: \(ext)"
            }
        }
    }

    /// Returns true if the file is ready to play.
    private func validateAndPrepareToPlay(url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            playerState = .failed(message: ValidationError.fileNotFound.description)
            playerError = ValidationError.fileNotFound.description
            return false
        }

        guard !isDirectory.boolValue else {
            playerState = .failed(message: ValidationError.fileIsDirectory.description)
            playerError = ValidationError.fileIsDirectory.description
            return false
        }

        guard FileManager.default.isReadableFile(atPath: url.path) else {
            playerState = .failed(message: ValidationError.fileNotReadable.description)
            playerError = ValidationError.fileNotReadable.description
            return false
        }

        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            if let size = attrs[.size] as? UInt64, size == 0 {
                playerState = .failed(message: ValidationError.fileIsEmpty.description)
                playerError = ValidationError.fileIsEmpty.description
                return false
            }
        } catch {
            Self.logger.error("\(Self.t)Validation failed: \(url.lastPathComponent): \(error.localizedDescription)")
            playerState = .failed(message: "Could not read file size")
            playerError = "Could not read file size"
            return false
        }

        let ext = url.pathExtension.lowercased()
        let supportedExtensions = ["mp4", "mov", "m4v", "mkv", "avi", "webm", "wmv", "flv", "3gp", "3g2"]
        if !supportedExtensions.contains(ext) {
            playerState = .failed(message: ValidationError.unsupportedExtension(ext.isEmpty ? "(none)" : ext).description)
            playerError = ValidationError.unsupportedExtension(ext.isEmpty ? "(none)" : ext).description
            return false
        }

        // Check iCloud placeholder — start download if not locally available.
        // For iCloud Drive files, `ubiquitousItemDownloadingStatus == .notDownloaded`
        // means only a lightweight stub exists on disk; demuxing/decoding it fails
        // (seen as -12906 / "File is empty"). Trigger a download first and short-
        // circuit so the normal play path doesn't run against a stub.
        do {
            let values = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
            if values.ubiquitousItemDownloadingStatus == .notDownloaded {
                if Self.verbose {
                    Self.logger.info("\(Self.t)iCloud 文件未下载，开始下载: \(url.lastPathComponent)")
                }
                startiCloudDownload(for: url)
                return false
            }
        } catch {
            // Not an iCloud file (no ubiquitous status) — proceed to play locally.
        }

        return true
    }

    // MARK: - iCloud Download

    /// Kicks off a background download of an iCloud Drive file, surfacing real
    /// progress through `.downloading(progress:)`, then auto-plays it once fully
    /// landed locally.
    ///
    /// Uses `FileManager.startDownloadingUbiquitousItem` (the iOS-recommended
    /// trigger for iCloud Drive containers) and polls `fileSizeKey` /
    /// `ubiquitousItemDownloadingStatusKey` for progress, since KVO across the
    /// ubiquity layer is unreliable. Unlike the macOS path, the post-download
    /// play goes through `selectEngineAndPlay` so the HEVC self-render route is
    /// preserved for `hev1` streams.
    private func startiCloudDownload(for url: URL) {
        cancelCurrentDownload()
        let downloadID = UUID()
        currentDownloadID = downloadID
        pendingPlayURL = url
        downloadProgress = 0
        playerState = .downloading(progress: 0)
        currentItemURL = url

        iCloudDownloadTask = Task { [weak self] in
            guard let self else { return }

            // Trigger the download. This returns immediately; actual bytes arrive
            // asynchronously and we observe them via the polling loop below.
            do {
                try FileManager.default.startDownloadingUbiquitousItem(at: url)
            } catch {
                if Self.verbose {
                    Self.logger.error("\(Self.t)iCloud 下载触发失败: \(error.localizedDescription)")
                }
                await MainActor.run {
                    guard self.currentDownloadID == downloadID else { return }
                    self.playerState = .failed(message: "iCloud download failed: \(error.localizedDescription)")
                    self.playerError = "iCloud download failed: \(error.localizedDescription)"
                }
                return
            }

            // Capture the expected (target) size on the first observation so we
            // can compute a fraction. iCloud stubs report the full target size
            // via fileAllocatedSizeKey/fileSizeKey even before bytes land, but to
            // be robust we record whichever we see first and refine it.
            var expectedSize: Int64 = 0
            var pollingTicks = 0
            let maxTicks = 240  // 240 × 0.5s = 2 min timeout

            while !Task.isCancelled {
                guard self.currentDownloadID == downloadID else { return }

                let values: URLResourceValues
                do {
                    values = try url.resourceValues(forKeys: [
                        .fileSizeKey,
                        .fileAllocatedSizeKey,
                        .ubiquitousItemDownloadingStatusKey
                    ])
                } catch {
                    // Transient read failure — keep polling.
                    pollingTicks += 1
                    if pollingTicks > maxTicks { break }
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    continue
                }

                let status = values.ubiquitousItemDownloadingStatus

                // Downloaded: flush to 100% and play.
                if status == .current {
                    if Self.verbose {
                        Self.logger.info("\(Self.t)iCloud 下载完成: \(url.lastPathComponent)")
                    }
                    await MainActor.run {
                        guard self.currentDownloadID == downloadID else { return }
                        self.downloadProgress = 1.0
                        self.playerState = .loading
                    }
                    await self.selectEngineAndPlay(url: url)
                    return
                }

                // Track expected size (largest seen is the true target).
                let currentSize = Int64(values.fileSize ?? 0)
                let allocated = Int64(values.fileAllocatedSize ?? 0)
                if currentSize > expectedSize { expectedSize = currentSize }
                if allocated > expectedSize { expectedSize = allocated }

                // Report progress if we have a usable denominator.
                let fraction: Double
                if expectedSize > 0 {
                    // While downloading, allocatedSize grows toward expectedSize.
                    fraction = min(0.99, Double(max(allocated, currentSize)) / Double(expectedSize))
                } else {
                    fraction = -1  // sentinel: no percentage, UI shows spinner
                }
                await MainActor.run {
                    guard self.currentDownloadID == downloadID else { return }
                    self.downloadProgress = fraction
                    self.playerState = .downloading(progress: fraction)
                }

                pollingTicks += 1
                if pollingTicks > maxTicks {
                    await MainActor.run {
                        guard self.currentDownloadID == downloadID else { return }
                        self.playerState = .failed(message: "iCloud download timed out")
                        self.playerError = "iCloud download timed out"
                    }
                    return
                }

                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }

        if Self.verbose {
            Self.logger.info("\(Self.t)开始 iCloud 下载: \(url.lastPathComponent)")
        }
    }

    /// Cancels the currently active iCloud download, if any.
    private func cancelCurrentDownload() {
        iCloudDownloadTask?.cancel()
        iCloudDownloadTask = nil
        currentDownloadID = nil
        pendingPlayURL = nil
        downloadProgress = 0
    }

    // MARK: - Progress

    public func saveProgress(_ progress: VideoPlaybackProgress, for item: VideoItem) {
        // Progress is tracked in memory.
        // Full persistence to SwiftData via VideoProgressRepo is handled
        // by ReelPodViewModel which observes PlaybackProviding state.
    }

    // MARK: - Queue Navigation

    public func selectNext() -> Bool {
        guard !playbackQueue.isEmpty,
              let current = currentItem,
              let currentIndex = playbackQueue.firstIndex(of: current.url),
              currentIndex < playbackQueue.count - 1 else {
            return false
        }

        let nextIndex = currentIndex + 1
        let nextURL = playbackQueue[nextIndex]
        if Self.verbose {
            Self.logger.info("\(Self.t)播放列表下一个: \(nextURL.lastPathComponent) (\(nextIndex + 1)/\(self.playbackQueue.count))")
        }
        play(url: nextURL)
        return true
    }

    public func selectPrevious() {
        guard !playbackQueue.isEmpty,
              let current = currentItem,
              let currentIndex = playbackQueue.firstIndex(of: current.url),
              currentIndex > 0 else {
            return
        }

        let prevIndex = currentIndex - 1
        let prevURL = playbackQueue[prevIndex]
        if Self.verbose {
            Self.logger.info("\(Self.t)播放列表上一个: \(prevURL.lastPathComponent) (\(prevIndex + 1)/\(self.playbackQueue.count))")
        }
        play(url: prevURL)
    }
}
