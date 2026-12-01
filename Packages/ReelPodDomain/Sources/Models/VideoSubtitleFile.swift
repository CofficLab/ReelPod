import Foundation

public enum VideoSubtitleFormat: String, Codable, CaseIterable, Sendable {
    case srt
    case vtt
    case ass

    public var title: String { rawValue.uppercased() }
}

public struct VideoSubtitleFile: Codable, Hashable, Identifiable, Sendable {
    public let url: URL
    public let format: VideoSubtitleFormat
    public let languageCode: String?

    public var id: URL { url }

    public var title: String {
        if let languageCode {
            return "\(languageCode) · \(format.title)"
        }

        return format.title
    }

    public init(url: URL, format: VideoSubtitleFormat, languageCode: String?) {
        self.url = url
        self.format = format
        self.languageCode = languageCode
    }
}

public enum VideoSubtitleFileSupport {
    public static let supportedExtensions: Set<String> = Set(VideoSubtitleFormat.allCases.map(\.rawValue))

    public static func isSupported(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    public static func subtitleFile(for url: URL, videoURL: URL) -> VideoSubtitleFile? {
        let subtitleExtension = url.pathExtension.lowercased()
        guard let format = VideoSubtitleFormat(rawValue: subtitleExtension) else { return nil }

        return VideoSubtitleFile(
            url: url,
            format: format,
            languageCode: languageCode(for: url, videoURL: videoURL)
        )
    }

    public static func matches(videoURL: URL, subtitleURL: URL) -> Bool {
        guard isSupported(subtitleURL) else { return false }

        let videoBaseName = videoURL.deletingPathExtension().lastPathComponent
        let subtitleBaseName = subtitleURL.deletingPathExtension().lastPathComponent

        return subtitleBaseName == videoBaseName || subtitleBaseName.hasPrefix("\(videoBaseName).")
    }

    private static func languageCode(for subtitleURL: URL, videoURL: URL) -> String? {
        let videoBaseName = videoURL.deletingPathExtension().lastPathComponent
        let subtitleBaseName = subtitleURL.deletingPathExtension().lastPathComponent
        let prefix = "\(videoBaseName)."

        guard subtitleBaseName.hasPrefix(prefix) else { return nil }
        let languageCode = String(subtitleBaseName.dropFirst(prefix.count))
        return languageCode.isEmpty ? nil : languageCode
    }
}
