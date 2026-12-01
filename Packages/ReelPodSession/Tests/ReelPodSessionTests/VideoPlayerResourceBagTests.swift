import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct VideoPlayerResourceBagTests {
    @Test
    func tearDownRunsCleanupActionsInReverseOrderOnce() {
        let bag = VideoPlayerResourceBag()
        var calls: [String] = []

        bag.insert { calls.append("timeObserver") }
        bag.insert { calls.append("endObserver") }
        bag.insert { calls.append("playerItem") }

        bag.tearDown()
        bag.tearDown()

        #expect(calls == ["playerItem", "endObserver", "timeObserver"])
        #expect(bag.isTornDown)
    }

    @Test
    func insertingAfterTearDownRunsCleanupImmediately() {
        let bag = VideoPlayerResourceBag()
        var cleanupCount = 0

        bag.tearDown()
        bag.insert { cleanupCount += 1 }

        #expect(cleanupCount == 1)
    }

    @Test
    func deinitRunsCleanupForForgottenBag() {
        var cleanupCount = 0

        do {
            let bag = VideoPlayerResourceBag()
            bag.insert { cleanupCount += 1 }
        }

        #expect(cleanupCount == 1)
    }
}
