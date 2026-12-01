import AVFoundation
import CoreMedia
import Combine
import os
import ReelPodDomain
import KernelCore
import ProviderPlayback
import ProviderReelPod
import ReelPodSuperLogKit
import SwiftUI
import PluginHEVCDecoder

/// Which decoding engine is currently handling playback.
public enum PlaybackEngine: String, Equatable {
    case avPlayer      // AVPlayer — handles H.264, MP4/MOV, AAC. Default.
    case hevcDecoder   // FFmpeg + VideoToolbox — handles HEVC, MKV, WebM, etc.
}

/// Plugin that owns video playback — uses AVPlayer by default, falls back to FFmpeg+VideoToolbox
/// (via HEVCDecoderPlugin) for HEVC files that AVPlayer can't decode.
@MainActor
public final class PlaybackPluginImpl: SuperPlugin, PlaybackProviding, ContentProviding, SuperLog {
    public nonisolated static let emoji = "▶️"
    public nonisolated static let author = "PlaybackPluginImpl"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.playback")

    // MARK: - SuperPlugin

    public nonisolated let id = "playback"
    public nonisolated let order = 400
    public nonisolated let displayName = "Playback"

    /// 播放是核心能力：必需，不可被禁用。
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(
            id: id,
            name: displayName,
            description: "视频播放引擎：AVPlayer 默认，HEVC/MKV 走 FFmpeg + VideoToolbox。",
            category: .core,
            policy: .required
        )
    }

    public init() {}

    public func onBoot(kernel: KernelCoreContainer) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)正在注册播放插件")
        }
        try kernel.registerProvider((any PlaybackProviding).self, self as any PlaybackProviding)
        // Resolve the HEVCDecoderPlugin (if it's been registered) so we can route
        // HEVC playback through FFmpeg + VideoToolbox. macOS-only：iOS 无 HEVC 引擎实现。
        #if os(macOS)
        if let providing = kernel.resolveProvider(HEVCDecoderPluginProviding.self) {
            hevcDecoderPlugin = providing as? HEVCDecoderPluginImpl
            if Self.verbose {
                Self.logger.info("\(Self.t)HEVCDecoderPlugin 已解析: isSupported=\(self.hevcDecoderPlugin?.isHEVCSupported ?? false)")
            }
        } else {
            if Self.verbose {
                Self.logger.warning("\(Self.t)HEVCDecoderPluginProviding 服务未在 kernel 中找到")
            }
        }
        #endif

        _contributions = [ContentContribution(
            id: id,
            title: displayName,
            view: PlaybackContentView(playback: self)
        )]
        if Self.verbose {
            Self.logger.info("\(Self.t)内容贡献已注册")
        }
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

    /// Which decoding engine is driving playback. Switched by `validateAndPrepareToPlay`
    /// when AVPlayer fails to play an HEVC stream. Exposed so PlaybackContentView can
    /// render the right player view (AVPlayer vs MetalVideoView).
    @Published public private(set) var engine: PlaybackEngine = .avPlayer

    /// Exposes the underlying AVPlayer for use by PlaybackContentView (AVPlayer engine).
    public private(set) var player: AVPlayer?

    #if os(macOS)
    /// Exposes the HEVCVideoPlayer for use by PlaybackContentView (HEVC engine).
    public private(set) var hevcPlayer: HEVCVideoPlayer?

    /// Resolved from the kernel's HEVCDecoderPlugin (set during `register(kernel:)`).
    private weak var hevcDecoderPlugin: HEVCDecoderPluginImpl?
    #endif

    private var playbackQueue: [URL] = []
    private var playbackQueueTitle: String?

    private var latestProgressPosition: TimeInterval = 0
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var rateObserver: NSKeyValueObservation?

    /// Combine subscriptions bridging HEVCVideoPlayer state into this plugin.
    private var hevcCancellables = Set<AnyCancellable>()

    // MARK: - iCloud Download via NSFileCoordinator

    private var iCloudDownloadTask: Task<Void, Never>?
    private var currentDownloadID: UUID?
    private var pendingPlayURL: URL?

    /// Uses NSFileCoordinator to read an iCloud file locally, then auto-plays.
    private func startiCloudDownload(for url: URL) {
        cancelCurrentDownload()
        let downloadID = UUID()
        currentDownloadID = downloadID
        pendingPlayURL = url
        downloadProgress = 0
        playerState = .downloading(progress: 0)

        iCloudDownloadTask = Task { [weak self] in
            guard let self else { return }

            // Run NSFileCoordinator on a background queue — it is synchronous and blocks
            let coordinatorResult: Result<URL, Error> = await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    var coordinatorError: NSError?
                    var localURL: URL?

                    // Acquire security-scoped resource on this background thread
                    let securityScoped = url.startAccessingSecurityScopedResource()
                    defer {
                        if securityScoped {
                            url.stopAccessingSecurityScopedResource()
                        }
                    }

                    let coordinator = NSFileCoordinator(filePresenter: nil)
                    coordinator.coordinate(readingItemAt: url, options: [], error: &coordinatorError) { coordinatedURL in
                        localURL = coordinatedURL
                    }

                    if let error = coordinatorError {
                        continuation.resume(returning: .failure(error))
                    } else if let u = localURL {
                        continuation.resume(returning: .success(u))
                    } else {
                        continuation.resume(returning: .failure(NSError(
                            domain: "PluginPlayback",
                            code: -1,
                            userInfo: [NSLocalizedDescriptionKey: "iCloud file is not available locally"]
                        )))
                    }
                }
            }

            guard !Task.isCancelled else { return }
            guard self.currentDownloadID == downloadID else { return }

            switch coordinatorResult {
            case .success(let playableURL):
                if Self.verbose {
                    Self.logger.info("\(Self.t)iCloud 文件已就绪: \(playableURL.lastPathComponent)")
                }
                await MainActor.run {
                    guard self.currentDownloadID == downloadID else { return }
                    self.downloadProgress = 1.0
                    self.playerState = .loading
                    self.configurePlayer(with: playableURL)
                    self.player?.play()
                    self.isPlaying = true
                    self.didFinishPlayback = false
                }
            case .failure(let error):
                if Self.verbose {
                    Self.logger.error("\(Self.t)iCloud 下载失败: \(error.localizedDescription)")
                }
                await MainActor.run {
                    guard self.currentDownloadID == downloadID else { return }
                    self.playerState = .failed(message: "iCloud download failed: \(error.localizedDescription)")
                    self.playerError = "iCloud download failed: \(error.localizedDescription)"
                }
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
        downloadProgress = 0
    }

    // MARK: - Pre-Playback Validation

    private enum ValidationError: CustomStringConvertible {
        case fileNotFound
        case fileNotReadable
        case fileIsDirectory
        case fileIsEmpty
        case unsupportedExtension(String)
        case iCloudNotDownloaded
        case securityScopedAccessDenied

        var description: String {
            switch self {
            case .fileNotFound: return "File does not exist"
            case .fileNotReadable: return "File is not readable"
            case .fileIsDirectory: return "Path is a directory, not a file"
            case .fileIsEmpty: return "File has zero bytes"
            case .unsupportedExtension(let ext): return "Unsupported video format: \(ext)"
            case .iCloudNotDownloaded: return "iCloud file not downloaded locally"
            case .securityScopedAccessDenied: return "Security-scoped resource access denied"
            }
        }
    }

    /// Validates a file URL and starts security-scoped access if needed.
    /// Returns `true` if the file is ready to play; otherwise logs error and returns `false`.
    private func validateAndPrepareToPlay(url: URL) -> Bool {
        let fileManager = FileManager.default

        // Check file exists
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            Self.logger.error("\(Self.t)Validation failed: \(ValidationError.fileNotFound.description) — \(url.lastPathComponent)")
            playerState = .failed(message: ValidationError.fileNotFound.description)
            playerError = ValidationError.fileNotFound.description
            return false
        }

        // Check not a directory
        if isDirectory.boolValue {
            Self.logger.error("\(Self.t)Validation failed: \(ValidationError.fileIsDirectory.description) — \(url.lastPathComponent)")
            playerState = .failed(message: ValidationError.fileIsDirectory.description)
            playerError = ValidationError.fileIsDirectory.description
            return false
        }

        // Check readable
        guard fileManager.isReadableFile(atPath: url.path) else {
            Self.logger.error("\(Self.t)Validation failed: \(ValidationError.fileNotReadable.description) — \(url.lastPathComponent)")
            playerState = .failed(message: ValidationError.fileNotReadable.description)
            playerError = ValidationError.fileNotReadable.description
            return false
        }

        // Check non-zero size
        do {
            let resourceValues = try url.resourceValues(forKeys: [.fileSizeKey])
            if let fileSize = resourceValues.fileSize, fileSize == 0 {
                Self.logger.error("\(Self.t)Validation failed: \(ValidationError.fileIsEmpty.description) — \(url.lastPathComponent)")
                playerState = .failed(message: ValidationError.fileIsEmpty.description)
                playerError = ValidationError.fileIsEmpty.description
                return false
            }
        } catch {
            Self.logger.error("\(Self.t)Validation failed: could not read file size — \(url.lastPathComponent): \(error.localizedDescription)")
            playerState = .failed(message: "Could not read file size")
            playerError = "Could not read file size"
            return false
        }

        // Check supported extension
        let supportedExtensions = ["mp4", "mov", "m4v", "avi", "mkv", "webm", "3gp", "qt"]
        let ext = url.pathExtension.lowercased()
        if ext.isEmpty || !supportedExtensions.contains(ext) {
            Self.logger.error("\(Self.t)Validation failed: \(ValidationError.unsupportedExtension(ext.isEmpty ? "(none)" : ext).description) — \(url.lastPathComponent)")
            playerState = .failed(message: ValidationError.unsupportedExtension(ext.isEmpty ? "(none)" : ext).description)
            playerError = ValidationError.unsupportedExtension(ext.isEmpty ? "(none)" : ext).description
            return false
        }

        // Check iCloud placeholder — start download if not locally available
        do {
            let resourceValues = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
            if let status = resourceValues.ubiquitousItemDownloadingStatus {
                if status == .notDownloaded {
                    if Self.verbose {
                        Self.logger.info("\(Self.t)文件在 iCloud 中，开始下载: \(url.lastPathComponent)")
                    }
                    startiCloudDownload(for: url)
                    return false
                }
            }
        } catch {
            // Non-iCloud file — ignore
        }

        // Start security-scoped access if needed
        if url.startAccessingSecurityScopedResource() {
            if Self.verbose {
                Self.logger.info("\(Self.t)安全范围访问已启动: \(url.lastPathComponent)")
            }
        }

        if Self.verbose {
            Self.logger.info("\(Self.t)验证通过: \(url.lastPathComponent)")
        }
        return true
    }

    // MARK: - AVPlayer Setup

    private func loadItem(for url: URL) -> AVPlayerItem {
        let asset = AVURLAsset(url: url)
        return AVPlayerItem(asset: asset)
    }

    private func configurePlayer(with url: URL) {
        player?.pause()
        removePlayerObservers()

        let playerItem = loadItem(for: url)
        player = AVPlayer(playerItem: playerItem)
        player?.rate = playbackRate.value

        if Self.verbose {
            Self.logger.info("\(Self.t)已配置播放器: \(url.lastPathComponent)")
        }

        statusObserver = playerItem.observe(\.status) { [weak self] item, _ in
            Task { @MainActor in
                guard let self else { return }
                switch item.status {
                case .readyToPlay:
                    self.duration = item.duration.seconds.isFinite ? item.duration.seconds : 0
                    self.playerState = .playing
                    if Self.verbose {
                        Self.logger.info("\(Self.t)播放器已就绪，时长: \(self.duration, format: .fixed(precision: 1))秒")
                    }
                case .failed:
                    self.duration = 0
                    self.playerState = .failed(message: item.error?.localizedDescription ?? "unknown")
                    self.playerError = item.error?.localizedDescription ?? "unknown"
                    if Self.verbose {
                        Self.logger.error("\(Self.t)播放器失败: \(item.error?.localizedDescription ?? "未知")")
                    }
                default:
                    break
                }
            }
        }

        rateObserver = player?.observe(\.rate) { [weak self] player, _ in
            Task { @MainActor in
                self?.isPlaying = player.rate > 0
            }
        }

        let interval = CMTime(seconds: 0.5, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserver = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
            }
        }

        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handlePlaybackEnded()
            }
        }

        // Resume from saved position if any
        if let resumePosition = currentItem?.progress.position, resumePosition > 5, !currentItem!.progress.isCompleted {
            player?.seek(to: CMTime(seconds: resumePosition, preferredTimescale: CMTimeScale(NSEC_PER_SEC)))
            if Self.verbose {
                Self.logger.info("\(Self.t)从位置恢复播放: \(resumePosition, format: .fixed(precision: 1))秒")
            }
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

    private func handlePlaybackEnded() {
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
                playCount: (item.progress.playCount) + 1,
                lastPlayedAt: Date(),
                completedAt: Date()
            )
            saveProgress(progress, for: item)
        }

        if !playbackQueue.isEmpty {
            _ = selectNext()
        }
    }

    // MARK: - Controls

    public func play(url: URL) {
        if Self.verbose {
            Self.logger.info("\(Self.t)Play: \(url.lastPathComponent)")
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

        // Decide which engine to use: AVPlayer (default) or HEVC decoder (macOS-only).
        Task { @MainActor in
            #if os(macOS)
            if await shouldUseHEVCEngine(for: url), let hevcPlayer = hevcDecoderPlugin?.hevcPlayer {
                engine = .hevcDecoder
                self.hevcPlayer = hevcPlayer
                self.observeHEVCPlayer(hevcPlayer)
                hevcPlayer.play(url: url)
                return
            }
            #endif
            engine = .avPlayer
            configurePlayer(with: url)
            player?.play()
        }
        isPlaying = true
        didFinishPlayback = false
    }

    /// Probe the file's video codec and decide whether AVPlayer can play it.
/// If the codec is HEVC (H.265), route through the HEVC decoder engine.
///
/// AVPlayer's `isPlayable` is unreliable for HEVC — it returns true even when
/// AVPlayer's HEVC decoder fails (audio plays, video shows QuickTime icon).
/// To get reliable behavior we always route HEVC content through the FFmpeg +
/// VideoToolbox pipeline, which uses Apple's hardware HEVC decoder directly.
    ///
    /// Returns `true` if the file should be played via the HEVC decoder.
    #if os(macOS)
    private func shouldUseHEVCEngine(for url: URL) async -> Bool {
        guard let plugin = hevcDecoderPlugin, plugin.isHEVCSupported else {
            if Self.verbose {
                Self.logger.info("\(Self.t)HEVC 引擎不可用 (plugin=\(self.hevcDecoderPlugin != nil), supported=\(self.hevcDecoderPlugin?.isHEVCSupported ?? false))")
            }
            return false
        }

        let asset = AVURLAsset(url: url)
        do {
            let tracks = try await asset.load(.tracks)
            let videoTracks = tracks.filter { $0.mediaType == .video }
            if Self.verbose {
                Self.logger.info("\(Self.t)探测: \(url.lastPathComponent) 有 \(videoTracks.count) 个视频轨道")
            }
            guard let firstTrack = videoTracks.first else {
                if Self.verbose {
                    Self.logger.warning("\(Self.t)探测: 没有视频轨道")
                }
                return false
            }

            let formatDescriptions = try await firstTrack.load(.formatDescriptions)
            if Self.verbose {
                Self.logger.info("\(Self.t)探测: \(url.lastPathComponent) 有 \(formatDescriptions.count) 个格式描述")
            }
            for desc in formatDescriptions {
                let codecType = CMFormatDescriptionGetMediaSubType(desc)
                let fourCC = String(format: "%c%c%c%c", (codecType >> 24) & 0xFF, (codecType >> 16) & 0xFF, (codecType >> 8) & 0xFF, codecType & 0xFF)
                // kCMVideoCodecType_HEVC = 'hvc1' (HEVC with out-of-band parameter sets)
                // 'hev1' is HEVC with in-band parameter sets (Annex B)
                // 'hvc1' / 'hev1' / kCMVideoCodecType_HEVCWithAlpha are all HEVC variants
                let isHEVC = (codecType == kCMVideoCodecType_HEVC
                              || codecType == kCMVideoCodecType_HEVCWithAlpha
                              || fourCC == "hev1")
                if Self.verbose {
                    Self.logger.info("\(Self.t)探测: codec FourCC=\(fourCC) hevc=\(isHEVC)")
                }
                if isHEVC {
                    if Self.verbose {
                        Self.logger.info("\(Self.t)正在切换到 HEVC 引擎")
                    }
                    return true
                }
            }
            if Self.verbose {
                Self.logger.info("\(Self.t)格式描述中没有 HEVC 编码器，保持使用 AVPlayer")
            }
        } catch {
            if Self.verbose {
                Self.logger.warning("\(Self.t)HEVC 探测失败: \(error.localizedDescription)")
            }
        }
        return false
    }
    #endif

    public func playQueue(urls: [URL], title: String?, startingAt index: Int) {
        if Self.verbose {
            Self.logger.info("\(Self.t)播放列表: \(title ?? "无标题"), 起始索引: \(index)")
        }
        guard !urls.isEmpty else { return }
        let clampedIndex = max(0, min(index, urls.count - 1))
        playbackQueue = urls
        playbackQueueTitle = title

        let url = urls[clampedIndex]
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
        configurePlayer(with: url)
        player?.play()
        isPlaying = true
        didFinishPlayback = false
    }

    public func stop() {
        if Self.verbose {
            Self.logger.info("\(Self.t)停止")
        }
        #if os(macOS)
        if engine == .hevcDecoder {
            hevcPlayer?.stop()
        } else {
            player?.pause()
            removePlayerObservers()
            player = nil
        }
        #else
        player?.pause()
        removePlayerObservers()
        player = nil
        #endif
        hevcCancellables.removeAll()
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
    }

    public func pause() {
        #if os(macOS)
        if engine == .hevcDecoder {
            hevcPlayer?.pause()
        } else {
            player?.pause()
        }
        #else
        player?.pause()
        #endif
        isPlaying = false
        playerState = .paused
        if Self.verbose {
            Self.logger.info("\(Self.t)在 \(self.currentTime, format: .fixed(precision: 1))秒 处暂停")
        }
    }

    public func resume() {
        #if os(macOS)
        if engine == .hevcDecoder {
            hevcPlayer?.resume()
        } else {
            player?.play()
        }
        #else
        player?.play()
        #endif
        isPlaying = true
        playerState = .playing
        if Self.verbose {
            Self.logger.info("\(Self.t)已恢复播放")
        }
    }

    public func seek(to time: TimeInterval) {
        #if os(macOS)
        if engine == .hevcDecoder {
            hevcPlayer?.seek(to: time)
        } else {
            let cmTime = CMTime(seconds: max(0, time), preferredTimescale: CMTimeScale(NSEC_PER_SEC))
            player?.seek(to: cmTime)
        }
        #else
        let cmTime = CMTime(seconds: max(0, time), preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player?.seek(to: cmTime)
        #endif
        currentTime = time
        if Self.verbose {
            Self.logger.info("\(Self.t)已跳转到: \(time, format: .fixed(precision: 1))秒")
        }
    }

    // MARK: - HEVC Player Bridge

    /// Subscribe to `HEVCVideoPlayer` published properties so that state
    /// changes from the MPV engine propagate to this plugin's published
    /// properties, which the view observes.
    #if os(macOS)
    private func observeHEVCPlayer(_ hevcPlayer: HEVCVideoPlayer) {
        hevcCancellables.removeAll()

        hevcPlayer.$playerState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.playerState = state
                if state == .finished {
                    self?.handlePlaybackEnded()
                }
            }
            .store(in: &hevcCancellables)

        hevcPlayer.$isPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] playing in
                self?.isPlaying = playing
            }
            .store(in: &hevcCancellables)

        hevcPlayer.$currentTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] time in
                self?.currentTime = time
            }
            .store(in: &hevcCancellables)

        hevcPlayer.$duration
            .receive(on: DispatchQueue.main)
            .sink { [weak self] dur in
                self?.duration = dur
            }
            .store(in: &hevcCancellables)

        hevcPlayer.$playerError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] err in
                self?.playerError = err
            }
            .store(in: &hevcCancellables)
    }
    #endif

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
        playerState = .loading
        playerError = nil
        let item = VideoItem(
            url: nextURL,
            title: nextURL.lastPathComponent,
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
        currentItemURL = nextURL
        configurePlayer(with: nextURL)
        player?.play()
        isPlaying = true
        didFinishPlayback = false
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
        playerState = .loading
        playerError = nil
        let item = VideoItem(
            url: prevURL,
            title: prevURL.lastPathComponent,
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
        currentItemURL = prevURL
        configurePlayer(with: prevURL)
        player?.play()
        isPlaying = true
        didFinishPlayback = false
    }
}
