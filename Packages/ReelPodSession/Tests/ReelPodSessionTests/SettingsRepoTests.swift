import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct SettingsRepoTests {
    @Test
    func loadReturnsDefaultsWhenNoPreferencesExist() {
        let suiteName = makeSuiteName()
        let defaults = makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsRepo(userDefaults: defaults).load()

        #expect(settings == .defaults)
    }

    @Test
    func savesAndReloadsLibraryPlaybackAndDownloadPreferences() {
        let suiteName = makeSuiteName()
        let defaults = makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let repo = SettingsRepo(userDefaults: defaults)

        repo.saveSortOrder(.sizeLargest)
        repo.saveViewMode(.grid)
        repo.saveAutoPlayNext(true)
        repo.saveRestoreLastPlaybackOnLaunch(false)
        repo.saveAllowsCellularDownloads(true)
        repo.savePlaybackRate(.oneAndHalf)
        repo.savePlaybackSkipInterval(.thirty)

        let settings = SettingsRepo(userDefaults: defaults).load()

        #expect(settings.sortOrder == .sizeLargest)
        #expect(settings.viewMode == .grid)
        #expect(settings.autoPlayNext)
        #expect(!settings.restoreLastPlaybackOnLaunch)
        #expect(settings.allowsCellularDownloads)
        #expect(settings.playbackRate == .oneAndHalf)
        #expect(settings.playbackSkipInterval == .thirty)
    }

    @Test
    func persistsLastSelectionUsingProgressRepoKey() {
        let suiteName = makeSuiteName()
        let defaults = makeDefaults(suiteName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let repo = SettingsRepo(userDefaults: defaults)
        let url = URL(filePath: "/repo/Course/Intro.mp4")

        repo.saveLastSelectionURL(url)

        #expect(repo.lastSelectionKey() == VideoProgressRepo.key(for: url))
    }

    private func makeSuiteName() -> String {
        "ReelPodSettingsRepoTests-\(UUID().uuidString)"
    }

    private func makeDefaults(suiteName: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
