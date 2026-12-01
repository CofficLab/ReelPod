import ReelPodDomain
import Foundation

struct ReelPodSettings: Equatable, Sendable {
    var sortOrder: VideoSortOrder
    var viewMode: VideoLibraryViewMode
    var autoPlayNext: Bool
    var restoreLastPlaybackOnLaunch: Bool
    var allowsCellularDownloads: Bool
    var playbackRate: PlaybackRate
    var playbackSkipInterval: PlaybackSkipInterval

    static let defaults = ReelPodSettings(
        sortOrder: .title,
        viewMode: .list,
        autoPlayNext: false,
        restoreLastPlaybackOnLaunch: true,
        allowsCellularDownloads: false,
        playbackRate: .normal,
        playbackSkipInterval: .fifteen
    )
}

struct SettingsRepo {
    private enum Key {
        static let sortOrder = "ReelPod.Library.SortOrder"
        static let viewMode = "ReelPod.Library.ViewMode"
        static let autoPlayNext = "ReelPod.Playback.AutoPlayNext"
        static let restoreLastPlayback = "ReelPod.Playback.RestoreLastOnLaunch"
        static let allowsCellularDownloads = "ReelPod.Downloads.AllowCellular"
        static let playbackRate = "ReelPod.Playback.Rate"
        static let playbackSkipInterval = "ReelPod.Playback.SkipInterval"
        static let lastSelection = "ReelPod.Playback.LastSelection"
    }

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func load() -> ReelPodSettings {
        var settings = ReelPodSettings.defaults

        if let rawSortOrder = userDefaults.string(forKey: Key.sortOrder),
           let sortOrder = VideoSortOrder(rawValue: rawSortOrder) {
            settings.sortOrder = sortOrder
        }

        if let rawViewMode = userDefaults.string(forKey: Key.viewMode),
           let viewMode = VideoLibraryViewMode(rawValue: rawViewMode) {
            settings.viewMode = viewMode
        }

        settings.autoPlayNext = userDefaults.bool(forKey: Key.autoPlayNext)

        if userDefaults.object(forKey: Key.restoreLastPlayback) != nil {
            settings.restoreLastPlaybackOnLaunch = userDefaults.bool(forKey: Key.restoreLastPlayback)
        }

        settings.allowsCellularDownloads = userDefaults.bool(forKey: Key.allowsCellularDownloads)

        if let rawPlaybackRate = userDefaults.string(forKey: Key.playbackRate),
           let playbackRate = PlaybackRate(rawValue: rawPlaybackRate) {
            settings.playbackRate = playbackRate
        }

        if let playbackSkipInterval = PlaybackSkipInterval(rawValue: userDefaults.integer(forKey: Key.playbackSkipInterval)) {
            settings.playbackSkipInterval = playbackSkipInterval
        }

        return settings
    }

    func saveSortOrder(_ sortOrder: VideoSortOrder) {
        userDefaults.set(sortOrder.rawValue, forKey: Key.sortOrder)
    }

    func saveViewMode(_ viewMode: VideoLibraryViewMode) {
        userDefaults.set(viewMode.rawValue, forKey: Key.viewMode)
    }

    func saveAutoPlayNext(_ isEnabled: Bool) {
        userDefaults.set(isEnabled, forKey: Key.autoPlayNext)
    }

    func saveRestoreLastPlaybackOnLaunch(_ isEnabled: Bool) {
        userDefaults.set(isEnabled, forKey: Key.restoreLastPlayback)
    }

    func saveAllowsCellularDownloads(_ isEnabled: Bool) {
        userDefaults.set(isEnabled, forKey: Key.allowsCellularDownloads)
    }

    func savePlaybackRate(_ rate: PlaybackRate) {
        userDefaults.set(rate.rawValue, forKey: Key.playbackRate)
    }

    func savePlaybackSkipInterval(_ interval: PlaybackSkipInterval) {
        userDefaults.set(interval.rawValue, forKey: Key.playbackSkipInterval)
    }

    func saveLastSelectionURL(_ url: URL) {
        userDefaults.set(VideoProgressRepo.key(for: url), forKey: Key.lastSelection)
    }

    func lastSelectionKey() -> String? {
        userDefaults.string(forKey: Key.lastSelection)
    }
}
