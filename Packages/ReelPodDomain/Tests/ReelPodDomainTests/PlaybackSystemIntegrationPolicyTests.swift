import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct PlaybackSystemIntegrationPolicyTests {
    @Test
    func airPlayUsesSystemRoutePickerButRequiresDeviceValidation() {
        let decision = PlaybackSystemIntegrationPolicy.decision(for: .airPlay)

        #expect(decision.status == .requiresDeviceValidation)
        #expect(decision.isOneZeroRequirement == false)
        #expect(decision.detail.contains("route picker"))
        #expect(decision.detail.contains("real-device validation"))
    }

    @Test
    func systemVolumeUsesPlatformControlsForOneZero() {
        let decision = PlaybackSystemIntegrationPolicy.decision(for: .systemVolume)

        #expect(decision.status == .useSystemPlayerControls)
        #expect(decision.isOneZeroRequirement)
    }

    @Test
    func systemMediaControlsAreDeferredAfterOneZero() {
        let decision = PlaybackSystemIntegrationPolicy.decision(for: .systemMediaControls)

        #expect(decision.status == .deferredAfterOneZero)
        #expect(decision.isOneZeroRequirement == false)
    }

    @Test
    func allPlaybackIntegrationFeaturesHaveDecisions() {
        #expect(PlaybackSystemIntegrationPolicy.oneZeroDecisions.count == PlaybackSystemIntegrationFeature.allCases.count)
    }
}
