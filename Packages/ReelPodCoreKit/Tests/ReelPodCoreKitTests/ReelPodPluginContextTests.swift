import Foundation
import Testing
@testable import ReelPodCoreKit

struct ReelPodPluginContextTests {
    @Test
    func resolvesRegisteredDependencies() {
        let context = ReelPodPluginContext(
            activeSectionID: "main",
            activeSectionTitle: "ReelPod",
            dependencies: ReelPodPluginDependencies { dependencies in
                dependencies.register(String.self, "value")
            }
        )

        #expect(context.resolve(String.self) == "value")
        #expect(context.resolve(Int.self) == nil)
    }

    @Test
    @MainActor
    func resolvesPlaybackActionsAndRepositoryState() {
        let repositoryURL = URL(filePath: "/repo", directoryHint: .isDirectory)
        var playedURL: URL?
        let actions = ReelPodPlaybackActions(
            play: { playedURL = $0 },
            playQueue: { _, _, _ in },
            stop: {}
        )
        let repositoryState = ReelPodRepositoryState(repositoryURL: repositoryURL)
        let context = ReelPodPluginContext(
            activeSectionID: "main",
            activeSectionTitle: "ReelPod",
            dependencies: ReelPodPluginDependencies { dependencies in
                dependencies.register(ReelPodPlaybackActions.self, actions)
                dependencies.register(ReelPodRepositoryState.self, repositoryState)
            }
        )

        context.resolve(ReelPodPlaybackActions.self)?.play(URL(filePath: "/repo/video.mp4"))
        #expect(playedURL?.lastPathComponent == "video.mp4")
        #expect(context.resolve(ReelPodRepositoryState.self)?.repositoryURL == repositoryURL)
    }
}
