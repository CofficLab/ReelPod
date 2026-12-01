import Foundation
import SwiftData
import Testing
import ReelPodDomain
@testable import ReelPodSession

@MainActor
struct ReelPodViewModelPlaybackTests {
    @Test
    func playSetsSelectionFromURL() throws {
        let viewModel = try makeViewModel()
        let url = URL(filePath: "/repo/Intro.mp4")

        viewModel.play(url: url)

        #expect(viewModel.selection?.url == url)
        #expect(viewModel.selection?.title == "Intro.mp4")
        #expect(viewModel.playbackQueue.isEmpty)
    }

    @Test
    func playQueueSetsQueueAndStartsAtIndex() throws {
        let viewModel = try makeViewModel()
        let first = URL(filePath: "/repo/Ep01.mp4")
        let second = URL(filePath: "/repo/Ep02.mp4")

        viewModel.playQueue(urls: [first, second], title: "Season 1", startingAt: 1)

        #expect(viewModel.playbackQueue == [first, second])
        #expect(viewModel.playbackQueueTitle == "Season 1")
        #expect(viewModel.selection?.url == second)
    }

    @Test
    func stopPlaybackClearsSelectionAndQueue() throws {
        let viewModel = try makeViewModel()
        let url = URL(filePath: "/repo/Intro.mp4")
        viewModel.playQueue(urls: [url], title: "Episode", startingAt: 0)

        viewModel.stopPlayback()

        #expect(viewModel.selection == nil)
        #expect(viewModel.playbackQueue.isEmpty)
        #expect(viewModel.playbackQueueTitle == nil)
    }

    @Test
    func queueNavigationMovesSelectionWithinQueue() throws {
        let viewModel = try makeViewModel()
        let first = URL(filePath: "/repo/Ep01.mp4")
        let second = URL(filePath: "/repo/Ep02.mp4")
        viewModel.playQueue(urls: [first, second], title: nil, startingAt: 0)

        #expect(viewModel.selectNextPlayableVideo(after: viewModel.selection!))
        #expect(viewModel.selection?.url == second)

        viewModel.selectPreviousPlayableVideo()
        #expect(viewModel.selection?.url == first)
    }

    private func makeViewModel() throws -> ReelPodViewModel {
        let schema = Schema([VideoEntry.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let services = ServiceContainer(modelContext: ModelContext(container))
        return ReelPodViewModel(services: services)
    }
}
