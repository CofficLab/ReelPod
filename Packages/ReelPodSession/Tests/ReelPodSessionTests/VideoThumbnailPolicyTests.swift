import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct VideoThumbnailPolicyTests {
    @Test
    func thumbnailGenerationConcurrencyIsBounded() {
        #expect(VideoThumbnailPolicy.maxConcurrentGenerations == 2)
    }
}
