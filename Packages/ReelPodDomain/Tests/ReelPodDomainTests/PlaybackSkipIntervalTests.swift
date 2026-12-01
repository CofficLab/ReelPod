import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct PlaybackSkipIntervalTests {
    @Test
    func intervalsExposeStableTitlesAndSeconds() {
        #expect(PlaybackSkipInterval.fifteen.title == "15 seconds")
        #expect(PlaybackSkipInterval.thirty.seconds == 30)
        #expect(PlaybackSkipInterval.sixty.rawValue == 60)
    }

    @Test
    func allCasesAreOrderedForSettings() {
        #expect(PlaybackSkipInterval.allCases.map(\.rawValue) == [5, 10, 15, 30, 60])
    }
}
