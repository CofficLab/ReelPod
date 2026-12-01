import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct PlaybackLifecyclePolicyTests {
    @Test
    func activeSceneKeepsPlaybackIntent() {
        #expect(PlaybackLifecyclePolicy.shared.action(for: .active) == .keepPlaying)
    }

    @Test
    func inactiveAndBackgroundBehaviorIsExplicitPerPlatform() {
        #if os(iOS)
        #expect(PlaybackLifecyclePolicy.shared.action(for: .inactive) == .pauseAndPersist)
        #expect(PlaybackLifecyclePolicy.shared.action(for: .background) == .pauseAndPersist)
        #else
        #expect(PlaybackLifecyclePolicy.shared.action(for: .inactive) == .keepPlaying)
        #expect(PlaybackLifecyclePolicy.shared.action(for: .background) == .keepPlaying)
        #endif
    }
}
