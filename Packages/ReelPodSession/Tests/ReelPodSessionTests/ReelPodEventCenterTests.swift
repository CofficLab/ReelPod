import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

@MainActor
struct ReelPodEventCenterTests {
    @Test
    func publishDeliversTypedEventsToSubscriber() {
        let center = ReelPodEventCenter()
        var received: [ReelPodEvent] = []
        let url = URL(filePath: "/repo/Intro.mp4")
        let progress = VideoPlaybackProgress(
            position: 12,
            duration: 100,
            playCount: 1,
            lastPlayedAt: Date(timeIntervalSince1970: 100),
            completedAt: nil
        )

        center.subscribe { event in
            received.append(event)
        }
        center.publish(.videoSelected(url))
        center.publish(.playbackProgressUpdated(url, progress))

        #expect(received == [
            .videoSelected(url),
            .playbackProgressUpdated(url, progress)
        ])
    }

    @Test
    func unsubscribeStopsDelivery() {
        let center = ReelPodEventCenter()
        var received: [ReelPodEvent] = []
        let token = center.subscribe { event in
            received.append(event)
        }

        center.unsubscribe(token)
        center.publish(.scanCompleted(repositoryURL: URL(filePath: "/repo"), videoCount: 2))

        #expect(received.isEmpty)
    }

    @Test
    func repositoryEventsUseRepositoryURLPayload() {
        let center = ReelPodEventCenter()
        var received: ReelPodEvent?
        let repositoryURL = URL(filePath: "/repo", directoryHint: .isDirectory)

        center.subscribe { event in
            received = event
        }
        center.publish(.repositoryUpdated(repositoryURL))

        #expect(received == .repositoryUpdated(repositoryURL))
    }
}
