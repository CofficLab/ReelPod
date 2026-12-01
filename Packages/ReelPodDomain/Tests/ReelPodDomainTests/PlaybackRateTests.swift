import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct PlaybackRateTests {
    @Test
    func ratesExposeStableTitlesAndValues() {
        #expect(PlaybackRate.normal.title == "1x")
        #expect(PlaybackRate.oneAndHalf.title == "1.5x")
        #expect(PlaybackRate.double.value == 2)
    }

    @Test
    func allCasesAreOrderedForMenus() {
        #expect(PlaybackRate.allCases.map(\.title) == ["0.5x", "0.75x", "1x", "1.25x", "1.5x", "2x"])
    }
}
