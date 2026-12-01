import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct VideoDownloadPolicyTests {
    @Test
    func blocksExpensiveNetworkWhenCellularDownloadsAreDisabled() {
        let policy = VideoDownloadPolicy(allowsCellularDownloads: false)

        let decision = policy.decision(for: NetworkCost(isExpensive: true))

        guard case .blocked(let message) = decision else {
            Issue.record("Expected cellular download to be blocked.")
            return
        }

        #expect(message.contains("Cellular downloads are disabled"))
    }

    @Test
    func allowsExpensiveNetworkWhenCellularDownloadsAreEnabled() {
        let policy = VideoDownloadPolicy(allowsCellularDownloads: true)

        #expect(policy.decision(for: NetworkCost(isExpensive: true)) == .allowed)
    }

    @Test
    func allowsNonExpensiveNetwork() {
        let policy = VideoDownloadPolicy(allowsCellularDownloads: false)

        #expect(policy.decision(for: NetworkCost(isExpensive: false)) == .allowed)
    }
}
