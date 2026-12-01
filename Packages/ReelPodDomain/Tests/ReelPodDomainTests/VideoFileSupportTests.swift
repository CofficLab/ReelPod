import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct VideoFileSupportTests {
    @Test
    func supportedExtensionsAreCaseInsensitive() {
        #expect(VideoFileSupport.isSupported(URL(filePath: "/tmp/Clip.MP4")))
        #expect(VideoFileSupport.isSupported(URL(filePath: "/tmp/movie.Mov")))
        #expect(VideoFileSupport.isSupported(URL(filePath: "/tmp/archive.webm")))
    }

    @Test
    func importContentTypesAreAvailable() {
        #expect(!VideoFileSupport.importContentTypes.isEmpty)
        #expect(VideoFileSupport.importContentTypes.contains { $0.conforms(to: .movie) })
        #expect(VideoFileSupport.importContentTypes.contains { $0.conforms(to: .video) })
    }

    @Test
    func unsupportedExtensionsAreRejected() {
        #expect(!VideoFileSupport.isSupported(URL(filePath: "/tmp/notes.txt")))
        #expect(!VideoFileSupport.isSupported(URL(filePath: "/tmp/image.jpeg")))
        #expect(!VideoFileSupport.isSupported(URL(filePath: "/tmp/video.mp4.txt")))
    }

    @Test
    func supportedSubtitleExtensionsAreCaseInsensitive() {
        #expect(VideoSubtitleFileSupport.isSupported(URL(filePath: "/tmp/Clip.SRT")))
        #expect(VideoSubtitleFileSupport.isSupported(URL(filePath: "/tmp/Clip.en.vtt")))
        #expect(VideoSubtitleFileSupport.isSupported(URL(filePath: "/tmp/Clip.zh-Hans.ass")))
    }

    @Test
    func subtitleMatchingUsesSameVideoBaseName() {
        let videoURL = URL(filePath: "/repo/Course/Intro.mp4")

        #expect(VideoSubtitleFileSupport.matches(videoURL: videoURL, subtitleURL: URL(filePath: "/repo/Course/Intro.srt")))
        #expect(VideoSubtitleFileSupport.matches(videoURL: videoURL, subtitleURL: URL(filePath: "/repo/Course/Intro.en.vtt")))
        #expect(!VideoSubtitleFileSupport.matches(videoURL: videoURL, subtitleURL: URL(filePath: "/repo/Course/Introduction.srt")))
    }

    @Test
    func subtitleFileExtractsFormatAndLanguageCode() {
        let videoURL = URL(filePath: "/repo/Course/Intro.mp4")
        let subtitle = VideoSubtitleFileSupport.subtitleFile(
            for: URL(filePath: "/repo/Course/Intro.zh-Hans.vtt"),
            videoURL: videoURL
        )

        #expect(subtitle?.format == .vtt)
        #expect(subtitle?.languageCode == "zh-Hans")
        #expect(subtitle?.title == "zh-Hans · VTT")
    }
}
