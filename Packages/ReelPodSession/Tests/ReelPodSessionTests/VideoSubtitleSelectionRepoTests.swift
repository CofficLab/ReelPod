import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

struct VideoSubtitleSelectionRepoTests {
    @Test
    func savesAndClearsSelectedSubtitlePerVideo() {
        let suiteName = "ReelPod.VideoSubtitleSelectionRepoTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let repo = VideoSubtitleSelectionRepo(userDefaults: defaults)
        let videoURL = URL(filePath: "/repo/Course.mp4")
        let subtitleURL = URL(filePath: "/repo/Course.en.srt")

        repo.setSelectedSubtitleURL(subtitleURL, for: videoURL)

        #expect(repo.selectedSubtitleURL(for: videoURL) == subtitleURL)

        repo.setSelectedSubtitleURL(nil, for: videoURL)

        #expect(repo.selectedSubtitleURL(for: videoURL) == nil)
    }
}
