import ReelPodDomain
import Foundation
import os
import SwiftUI
import ReelPodSuperLogKit
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

@MainActor
public final class ReelPodViewModel: ObservableObject, SuperLog {
    public static let logger = Logger(subsystem: "com.coffic.reelpod", category: "viewmodel")
    public static let emoji = "🎬"
    public static let verbose = false

    @Published public private(set) var videos: [VideoItem] = []
    @Published public private(set) var repositoryURL: URL?
    @Published public private(set) var repositoryHealth: RepositoryHealth = .unavailable
    @Published public private(set) var state: RepositoryState = .idle
    @Published public private(set) var isImporting = false
    @Published public private(set) var isRebuildingIndex = false
    @Published public private(set) var playlistKeys: [String] = []
    @Published public var importErrorMessage: String?
    @Published public var libraryErrorMessage: String?
    @Published public var selection: VideoItem? {
        didSet {
            guard let selection else { return }
            settingsRepo.saveLastSelectionURL(selection.url)
            if oldValue?.url != selection.url {
                eventCenter.publish(.videoSelected(selection.url))
            }
        }
    }
    @Published public var searchText = ""
    @Published public var sortOrder: VideoSortOrder = .title {
        didSet { settingsRepo.saveSortOrder(sortOrder) }
    }
    @Published public var watchFilter: VideoWatchFilter = .all
    @Published public var viewMode: VideoLibraryViewMode = .list {
        didSet { settingsRepo.saveViewMode(viewMode) }
    }
    @Published public var libraryScope: VideoLibraryScope = .all {
        didSet {
            switch libraryScope {
            case .all:
                selectedFolder = nil
                selectedSmartCollection = nil
            case .folders:
                selectedSmartCollection = nil
                if selectedFolder == nil {
                    selectedFolder = folderSummaries.first
                }
            case .smartCollections:
                selectedFolder = nil
                if selectedSmartCollection == nil {
                    selectedSmartCollection = smartCollections.first
                }
            }
        }
    }
    @Published public var selectedFolder: VideoFolderSummary?
    @Published public var selectedSmartCollection: VideoSmartCollection?
    @Published public var isAutoPlayNextEnabled = false {
        didSet { settingsRepo.saveAutoPlayNext(isAutoPlayNextEnabled) }
    }
    @Published public var restoresLastPlaybackOnLaunch = true {
        didSet { settingsRepo.saveRestoreLastPlaybackOnLaunch(restoresLastPlaybackOnLaunch) }
    }
    @Published public var allowsCellularDownloads = false {
        didSet { settingsRepo.saveAllowsCellularDownloads(allowsCellularDownloads) }
    }
    @Published public var playbackRate: PlaybackRate = .normal {
        didSet { settingsRepo.savePlaybackRate(playbackRate) }
    }
    @Published public var playbackSkipInterval: PlaybackSkipInterval = .fifteen {
        didSet { settingsRepo.savePlaybackSkipInterval(playbackSkipInterval) }
    }
    @Published public private(set) var playbackQueue: [URL] = []
    @Published public private(set) var playbackQueueTitle: String?

    private let services: ServiceContainer

    private var storageProvider: StorageProvider { services.storage.provider }
    private var fileSystem: FileSystemProviding { services.storage.fileSystem }
    private var availabilityResolver: VideoAvailabilityResolver { services.library.availabilityResolver }
    private var importer: VideoImporter { services.importService.importer }
    private var progressRepo: VideoProgressRepo { services.playback.progressRepo }
    private var playlistRepo: VideoPlaylistRepo { services.playback.playlistRepo }
    private var libraryProvider: LibraryProvider { services.library.libraryProvider }
    private var videoRepo: VideoRepo { services.library.videoRepo }
    private var settingsRepo: SettingsRepo { services.settings.settingsRepo }
    private var eventCenter: ReelPodEventCenter { services.events }
    private var refreshTask: Task<Void, Never>?
    private var changeRefreshTask: Task<Void, Never>?
    private var activeRefreshID = UUID()

    public var displayedVideos: [VideoItem] {
        libraryProvider.displayedVideos(
            for: LibraryDisplayRequest(
                videos: videos,
                repositoryURL: repositoryURL,
                searchText: searchText,
                sortOrder: sortOrder,
                watchFilter: watchFilter,
                libraryScope: libraryScope,
                selectedFolder: selectedFolder,
                selectedSmartCollection: selectedSmartCollection
            )
        )
    }

    public var recentlyPlayedVideos: [VideoItem] {
        libraryProvider.recentlyPlayedVideos(from: videos)
    }

    public var favoriteVideos: [VideoItem] {
        libraryProvider.favoriteVideos(from: videos)
    }

    public var playlistVideos: [VideoItem] {
        let videosByKey = Dictionary(uniqueKeysWithValues: videos.map { (VideoProgressRepo.key(for: $0.url), $0) })
        return playlistKeys.compactMap { videosByKey[$0] }
    }

    public var folderSummaries: [VideoFolderSummary] {
        libraryProvider.folderSummaries(from: videos, repositoryURL: repositoryURL)
    }

    public var smartCollections: [VideoSmartCollection] {
        libraryProvider.smartCollections(from: videos)
    }

    public var duplicateGroups: [VideoDuplicateGroup] {
        libraryProvider.duplicateGroups(in: videos)
    }

    public var canSelectPreviousPlayableVideo: Bool {
        guard let selection else { return false }
        return previousPlayableVideo(before: selection) != nil
    }

    public var canSelectNextPlayableVideo: Bool {
        guard let selection else { return false }
        return nextPlayableVideo(after: selection) != nil
    }

    deinit {
        refreshTask?.cancel()
        changeRefreshTask?.cancel()
    }


    public init(services: ServiceContainer) {
        self.services = services
        let settings = settingsRepo.load()
        sortOrder = settings.sortOrder
        viewMode = settings.viewMode
        isAutoPlayNextEnabled = settings.autoPlayNext
        restoresLastPlaybackOnLaunch = settings.restoreLastPlaybackOnLaunch
        allowsCellularDownloads = settings.allowsCellularDownloads
        playbackRate = settings.playbackRate
        playbackSkipInterval = settings.playbackSkipInterval
        playlistKeys = playlistRepo.loadKeys()
    }

    public func refresh() {
        Self.logger.info("\(Self.t)refresh() called, current repositoryURL: \(self.repositoryURL?.path ?? "nil")")
        startRepositoryRefresh()
    }

    private func startRepositoryRefresh(after delay: Duration? = nil) {
        Self.logger.info("\(Self.t)startRepositoryRefresh() called, delay: \(delay.map { "\($0)" } ?? "none")")
        refreshTask?.cancel()
        let refreshID = UUID()
        activeRefreshID = refreshID
        refreshTask = Task {
            if let delay {
                try? await Task.sleep(for: delay)
            }
            guard !Task.isCancelled else { 
                Self.logger.info("\(Self.t)startRepositoryRefresh() cancelled before load")
                return 
            }
            Self.logger.info("\(Self.t)startRepositoryRefresh() calling loadRepository, refreshID: \(refreshID)")
            await loadRepository(refreshID: refreshID, forceFullScan: false)
        }
    }

    public func openRepository() {
        guard let repositoryURL else { return }

        #if os(macOS)
        NSWorkspace.shared.open(repositoryURL)
        #elseif os(iOS)
        // iOS: use document picker to let user browse to the repository in Files
        openDocumentPicker(at: repositoryURL)
        #endif
    }

    /// iOS-only: opens a document picker so the user can browse to the
    /// repository folder inside the Files app.
    #if os(iOS)
    private func openDocumentPicker(at url: URL) {
        // Store URL for later retrieval (document picker callback)
        pendingDocumentPickerURL = url

        // Present UIDocumentPickerViewController to open the folder in Files
        guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let rootVC = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }

        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        picker.allowsMultipleSelection = false

        // Find the topmost presented VC
        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }

        topVC.present(picker, animated: true)
    }

    private var pendingDocumentPickerURL: URL?
    #endif

    public func openLocation(for item: VideoItem) {
        #if os(macOS)
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
        #elseif os(iOS)
        UIApplication.shared.open(item.url)
        #endif
    }

    public func requestDownload(_ item: VideoItem) {
        let policy = VideoDownloadPolicy(allowsCellularDownloads: allowsCellularDownloads)
        switch policy.decision(for: NetworkCostMonitor.shared.currentCost) {
        case .allowed:
            break
        case .blocked(let message):
            libraryErrorMessage = message
            return
        }

        do {
            try fileSystem.startDownloadingUbiquitousItem(at: item.url)
            updateAvailability(.iCloudDownloading, for: item.url)
        } catch {
            updateAvailability(.unavailable(error.localizedDescription), for: item.url)
        }
    }

    public func refreshAvailability(for item: VideoItem) {
        let keys: Set<URLResourceKey> = [
            .isUbiquitousItemKey,
            .ubiquitousItemDownloadingErrorKey,
            .ubiquitousItemDownloadingStatusKey
        ]
        let values = try? item.url.resourceValues(forKeys: keys)
        updateAvailability(availabilityResolver.availability(for: item.url, values: values), for: item.url)
    }

    public func saveProgress(_ progress: VideoPlaybackProgress, for item: VideoItem) {
        try? progressRepo.setProgress(progress.fraction, for: item.url)
        updateProgress(progress, for: item.url)
        eventCenter.publish(.playbackProgressUpdated(item.url, progress))
    }

    public func clearPlaybackHistory() {
        videos = videos.map { item in
            item.replacingProgress(.empty)
        }

        if let selectedURL = selection?.url {
            selection = videos.first { $0.url == selectedURL }
        }
    }

    public func clearProgress(for item: VideoItem) {
        try? progressRepo.setProgress(0.0, for: item.url)
        updateProgress(.empty, for: item.url)
    }

    public func toggleFavorite(for item: VideoItem) {
        let newValue = !item.isFavorite
        try? progressRepo.setFavorite(newValue, for: item.url)
        updateFavorite(newValue, for: item.url)
    }

    public func updateTags(_ tags: [String], for item: VideoItem) {
        try? progressRepo.setTags(tags, for: item.url)
        updateTags(tags, for: item.url)
    }

    public func updateRating(_ rating: VideoRating?, for item: VideoItem) {
        try? progressRepo.setRating(rating?.value, for: item.url)
        updateRating(rating, for: item.url)
    }

    public func isInPlaylist(_ item: VideoItem) -> Bool {
        playlistKeys.contains(VideoProgressRepo.key(for: item.url))
    }

    public func togglePlaylistMembership(for item: VideoItem) {
        if isInPlaylist(item) {
            playlistRepo.remove(item.url)
        } else {
            playlistRepo.add(item.url)
        }

        playlistKeys = playlistRepo.loadKeys()
    }

    public func clearThumbnailCache() {
        Task {
            await VideoThumbnailCache.shared.clear()
        }
    }

    public func rebuildLibraryIndex() {
        refreshTask?.cancel()
        let refreshID = UUID()
        activeRefreshID = refreshID
        refreshTask = Task {
            isRebuildingIndex = true
            defer { isRebuildingIndex = false }

            libraryErrorMessage = nil
            await VideoThumbnailCache.shared.clear()
            await loadRepository(refreshID: refreshID, forceFullScan: true)
        }
    }

    public func importVideos(from sourceURLs: [URL]) async {
        guard !sourceURLs.isEmpty else { return }
        isImporting = true
        importErrorMessage = nil

        do {
            let root = try prepareRepositoryIfNeeded()
            _ = try await importer.importVideos(from: sourceURLs, to: root)
            isImporting = false
            await loadRepository()
        } catch {
            isImporting = false
            importErrorMessage = error.localizedDescription
        }
    }

    public func clearImportError() {
        importErrorMessage = nil
    }

    public func deleteVideo(_ item: VideoItem) {
        do {
            try fileSystem.removeItem(at: item.url)
            try? progressRepo.setProgress(0.0, for: item.url)
            try? progressRepo.setTags([], for: item.url)
            try? progressRepo.setRating(nil, for: item.url)
            playlistRepo.remove(item.url)
            playlistKeys = playlistRepo.loadKeys()
            videos.removeAll { $0.url == item.url }

            if selection?.url == item.url {
                selection = videos.first
            }

            if let repositoryURL {
                state = .ready(repositoryURL, videos.count)
            }
        } catch {
            libraryErrorMessage = error.localizedDescription
        }
    }

    public func renameVideo(_ item: VideoItem, to proposedName: String) {
        do {
            let destinationURL = try renameDestinationURL(for: item, proposedName: proposedName)
            let tags = (try? progressRepo.tags(for: item.url)) ?? []
            let rating = try? progressRepo.rating(for: item.url)
            try fileSystem.moveItem(at: item.url, to: destinationURL)
            try? progressRepo.setTags([], for: item.url)
            try? progressRepo.setTags(tags, for: destinationURL)
            try? progressRepo.setRating(nil, for: item.url)
            try? progressRepo.setRating(rating, for: destinationURL)
            playlistRepo.move(from: item.url, to: destinationURL)
            playlistKeys = playlistRepo.loadKeys()
            refresh()
        } catch {
            libraryErrorMessage = error.localizedDescription
        }
    }

    public func createFolder(named proposedName: String) {
        do {
            let folderURL = try folderDestinationURL(for: proposedName)
            try fileSystem.createDirectory(at: folderURL, withIntermediateDirectories: false)
            repositoryHealth = storageProvider.health(for: repositoryURL)
            refresh()
        } catch {
            libraryErrorMessage = error.localizedDescription
        }
    }

    @discardableResult
    public func selectNextPlayableVideo(after item: VideoItem) -> Bool {
        guard let nextVideo = nextPlayableVideo(after: item) else {
            return false
        }

        selection = nextVideo
        return true
    }

    public func selectNextPlayableVideo() {
        guard let selection else { return }
        selectNextPlayableVideo(after: selection)
    }

    public func selectPreviousPlayableVideo() {
        guard let selection,
              let previousVideo = previousPlayableVideo(before: selection) else {
            return
        }

        self.selection = previousVideo
    }

    public func clearLibraryError() {
        libraryErrorMessage = nil
    }

    public func play(url: URL) {
        playbackQueue = []
        playbackQueueTitle = nil
        selection = videoItem(for: url)
    }

    public func playQueue(urls: [URL], title: String?, startingAt index: Int) {
        guard !urls.isEmpty else { return }
        let clampedIndex = max(0, min(index, urls.count - 1))
        playbackQueue = urls
        playbackQueueTitle = title
        selection = videoItem(for: urls[clampedIndex])
    }

    public func stopPlayback() {
        playbackQueue = []
        playbackQueueTitle = nil
        selection = nil
    }

    public var playbackQueueItems: [VideoItem] {
        playbackQueue.map { videoItem(for: $0) }
    }

    private func loadRepository() async {
        await loadRepository(refreshID: nil, forceFullScan: false)
    }

    private func loadRepository(refreshID: UUID?, forceFullScan: Bool) async {
        state = .locating

        do {
            let storageSnapshot = try storageProvider.prepareRepository()
            let root = storageSnapshot.url
            repositoryURL = root
            repositoryHealth = storageSnapshot.health
            state = .scanning(root)

            let progressByKey = (try? progressRepo.loadProgressMetadata()) ?? [:]
            let favoriteKeys = (try? progressRepo.loadFavoriteKeys()) ?? []
            let tagsByKey = (try? progressRepo.loadTagsMetadata()) ?? [:]
            let ratingsByKey = (try? progressRepo.loadRatingsMetadata()) ?? [:]
            let snapshot = try await videoRepo.scan(
                root: root,
                forceFullScan: forceFullScan,
                metadata: VideoScanMetadata(
                    progressByKey: progressByKey,
                    progressByIdentityKey: [:],
                    favoriteKeys: favoriteKeys,
                    tagsByKey: tagsByKey,
                    ratingsByKey: ratingsByKey
                )
            )
            let scannedVideos = snapshot.items
            videos = scannedVideos
            playlistKeys = playlistRepo.loadKeys().filter { key in
                scannedVideos.contains { VideoProgressRepo.key(for: $0.url) == key }
            }
            reconcileSelectedFolder()
            reconcileSelectedSmartCollection()
            selection = preferredSelection(from: scannedVideos)
            state = .ready(root, scannedVideos.count)
            eventCenter.publish(.scanCompleted(repositoryURL: root, videoCount: scannedVideos.count))
            startMonitoringRepository(at: root)
        } catch is CancellationError {
            if refreshID == nil || refreshID == activeRefreshID {
                state = .idle
            }
        } catch {
            guard refreshID == nil || refreshID == activeRefreshID else { return }
            videos = []
            selection = nil
            repositoryURL = nil
            repositoryHealth = storageProvider.health(for: nil)
            state = .unavailable(error.localizedDescription)
            stopMonitoringRepository()
        }
    }

    private func prepareRepositoryIfNeeded() throws -> URL {
        if let repositoryURL {
            repositoryHealth = storageProvider.health(for: repositoryURL)
            return repositoryURL
        }

        let storageSnapshot = try storageProvider.prepareRepository()
        repositoryURL = storageSnapshot.url
        repositoryHealth = storageSnapshot.health
        return storageSnapshot.url
    }

    private func startMonitoringRepository(at root: URL) {
        storageProvider.startMonitoringRepository(at: root) { [weak self] in
            self?.eventCenter.publish(.repositoryUpdated(root))
            self?.scheduleRepositoryChangeRefresh()
        }
    }

    private func stopMonitoringRepository() {
        changeRefreshTask?.cancel()
        changeRefreshTask = nil
        storageProvider.stopMonitoringRepository()
    }

    private func scheduleRepositoryChangeRefresh() {
        changeRefreshTask?.cancel()
        changeRefreshTask = Task {
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            startRepositoryRefresh()
        }
    }

    private func reconcileSelectedFolder() {
        selectedFolder = libraryProvider.preferredFolder(
            current: selectedFolder,
            in: folderSummaries,
            scope: libraryScope
        )
    }

    private func reconcileSelectedSmartCollection() {
        selectedSmartCollection = libraryProvider.preferredSmartCollection(
            current: selectedSmartCollection,
            in: smartCollections,
            scope: libraryScope
        )
    }

    private func preferredSelection(from scannedVideos: [VideoItem]) -> VideoItem? {
        if let selectedURL = selection?.url,
           let retainedSelection = scannedVideos.first(where: { $0.url == selectedURL }) {
            return retainedSelection
        }

        guard restoresLastPlaybackOnLaunch else {
            return scannedVideos.first
        }

        if let lastSelectionKey = settingsRepo.lastSelectionKey(),
           let lastSelection = scannedVideos.first(where: { VideoProgressRepo.key(for: $0.url) == lastSelectionKey }) {
            return lastSelection
        }

        return scannedVideos
            .compactMap { item -> (item: VideoItem, playedAt: Date)? in
                guard let playedAt = item.progress.lastPlayedAt else { return nil }
                return (item, playedAt)
            }
            .max { lhs, rhs in lhs.playedAt < rhs.playedAt }?
            .item ?? scannedVideos.first
    }

    private func updateAvailability(_ availability: VideoAvailability, for url: URL) {
        videos = videos.map { item in
            item.url == url ? item.replacingAvailability(availability) : item
        }

        if selection?.url == url {
            selection = videos.first { $0.url == url }
        }
    }

    private func updateProgress(_ progress: VideoPlaybackProgress, for url: URL) {
        videos = videos.map { item in
            item.url == url ? item.replacingProgress(progress) : item
        }

        if selection?.url == url {
            selection = videos.first { $0.url == url }
        }
    }

    private func updateFavorite(_ isFavorite: Bool, for url: URL) {
        videos = videos.map { item in
            item.url == url ? item.replacingFavorite(isFavorite) : item
        }

        if selection?.url == url {
            selection = videos.first { $0.url == url }
        }
    }

    private func updateTags(_ tags: [String], for url: URL) {
        videos = videos.map { item in
            item.url == url ? item.replacingTags(tags) : item
        }

        if selection?.url == url {
            selection = videos.first { $0.url == url }
        }
    }

    private func updateRating(_ rating: VideoRating?, for url: URL) {
        videos = videos.map { item in
            item.url == url ? item.replacingRating(rating) : item
        }

        if selection?.url == url {
            selection = videos.first { $0.url == url }
        }
    }

    private func previousPlayableVideo(before item: VideoItem) -> VideoItem? {
        if let queueIndex = playbackQueue.firstIndex(of: item.url),
           queueIndex > 0 {
            return videoItem(for: playbackQueue[queueIndex - 1])
        }

        if let playlistIndex = playlistVideos.firstIndex(where: { $0.url == item.url }),
           let previousPlaylistVideo = playlistVideos[..<playlistIndex].last(where: \.isPlayable) {
            return previousPlaylistVideo
        }

        return libraryProvider.previousPlayableVideo(before: item, in: displayedVideos)
    }

    private func nextPlayableVideo(after item: VideoItem) -> VideoItem? {
        if let queueIndex = playbackQueue.firstIndex(of: item.url),
           queueIndex < playbackQueue.count - 1 {
            return videoItem(for: playbackQueue[queueIndex + 1])
        }

        if let playlistIndex = playlistVideos.firstIndex(where: { $0.url == item.url }),
           let nextPlaylistVideo = playlistVideos.dropFirst(playlistIndex + 1).first(where: \.isPlayable) {
            return nextPlaylistVideo
        }

        return libraryProvider.nextPlayableVideo(after: item, in: displayedVideos)
    }

    private func renameDestinationURL(for item: VideoItem, proposedName: String) throws -> URL {
        let trimmedName = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        try validateFileSystemName(trimmedName)

        let currentExtension = item.url.pathExtension
        let baseName = URL(filePath: trimmedName).deletingPathExtension().lastPathComponent
        let fileName = currentExtension.isEmpty ? baseName : "\(baseName).\(currentExtension)"
        let destinationURL = item.url.deletingLastPathComponent().appendingPathComponent(fileName)

        guard destinationURL.standardizedFileURL != item.url.standardizedFileURL else {
            throw VideoLibraryFileError.unchangedName
        }

        guard !hasCaseInsensitiveNameConflict(
            destinationURL.lastPathComponent,
            in: destinationURL.deletingLastPathComponent(),
            excluding: item.url.lastPathComponent
        ) else {
            throw VideoLibraryFileError.nameAlreadyExists
        }

        return destinationURL
    }

    private func folderDestinationURL(for proposedName: String) throws -> URL {
        let trimmedName = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        try validateFileSystemName(trimmedName)

        let root = try prepareRepositoryIfNeeded()

        let folderURL = root.appendingPathComponent(trimmedName, isDirectory: true)
        guard !hasCaseInsensitiveNameConflict(trimmedName, in: root) else {
            throw VideoLibraryFileError.nameAlreadyExists
        }

        return folderURL
    }

    private func hasCaseInsensitiveNameConflict(
        _ name: String,
        in directoryURL: URL,
        excluding currentName: String? = nil
    ) -> Bool {
        let targetName = name.lowercased()
        let excludedName = currentName?.lowercased()

        if targetName != excludedName && fileSystem.fileExists(at: directoryURL.appendingPathComponent(name)) {
            return true
        }

        let siblingNames = (try? fileSystem.contentsOfDirectory(at: directoryURL)) ?? []
        return siblingNames.contains { siblingName in
            siblingName.lowercased() == targetName && siblingName.lowercased() != excludedName
        }
    }

    private func validateFileSystemName(_ name: String) throws {
        guard !name.isEmpty else {
            throw VideoLibraryFileError.emptyName
        }

        guard name != "." && name != ".." else {
            throw VideoLibraryFileError.invalidName
        }

        guard !name.contains("/") && !name.contains(":") else {
            throw VideoLibraryFileError.invalidName
        }
    }

    private func videoItem(for url: URL) -> VideoItem {
        if let existing = videos.first(where: { $0.url == url }) {
            return existing
        }

        let keys: Set<URLResourceKey> = [
            .fileSizeKey,
            .isUbiquitousItemKey,
            .ubiquitousItemDownloadingErrorKey,
            .ubiquitousItemDownloadingStatusKey
        ]
        let values = try? url.resourceValues(forKeys: keys)
        let size = Int64(values?.fileSize ?? 0)
        let availability = availabilityResolver.availability(for: url, values: values)

        return VideoItem(
            url: url,
            title: url.lastPathComponent,
            size: size,
            modifiedAt: nil,
            duration: nil,
            mediaInfo: nil,
            subtitles: [],
            tags: [],
            rating: nil,
            availability: availability,
            progress: .empty,
            isFavorite: false
        )
    }
}

enum VideoLibraryFileError: LocalizedError {
    case emptyName
    case invalidName
    case unchangedName
    case nameAlreadyExists

    public var errorDescription: String? {
        switch self {
        case .emptyName:
            String(localized: "Enter a name.", bundle: .module)
        case .invalidName:
            String(localized: "Names cannot contain path separators.", bundle: .module)
        case .unchangedName:
            String(localized: "Enter a different name.", bundle: .module)
        case .nameAlreadyExists:
            String(localized: "An item with that name already exists in this folder.", bundle: .module)
        }
    }
}
