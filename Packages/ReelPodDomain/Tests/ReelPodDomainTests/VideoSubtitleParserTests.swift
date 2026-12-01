import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct VideoSubtitleParserTests {
    @Test
    func parsesSRTCuesWithCommaMilliseconds() {
        let contents = """
        1
        00:00:01,000 --> 00:00:03,500
        Hello
        world

        2
        00:00:04,000 --> 00:00:05,000
        Next cue
        """

        let cues = VideoSubtitleParser.cues(from: contents, format: .srt)

        #expect(cues == [
            VideoSubtitleCue(start: 1, end: 3.5, text: "Hello\nworld"),
            VideoSubtitleCue(start: 4, end: 5, text: "Next cue")
        ])
        #expect(VideoSubtitleParser.cueText(at: 2, in: cues) == "Hello\nworld")
        #expect(VideoSubtitleParser.cueText(at: 3.5, in: cues) == nil)
    }

    @Test
    func parsesWebVTTCuesAndRemovesInlineTags() {
        let contents = """
        WEBVTT

        00:01.000 --> 00:02.250
        <v Speaker>Hi there</v>
        """

        let cues = VideoSubtitleParser.cues(from: contents, format: .vtt)

        #expect(cues == [
            VideoSubtitleCue(start: 1, end: 2.25, text: "Hi there")
        ])
    }

    @Test
    func assIsRecognizedButNotRenderedByTheLightweightParser() {
        let cues = VideoSubtitleParser.cues(
            from: "Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,Hello",
            format: .ass
        )

        #expect(cues.isEmpty)
    }
}

