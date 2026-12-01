import Foundation

public struct VideoSubtitleCue: Equatable, Sendable {
    public let start: TimeInterval
    public let end: TimeInterval
    public let text: String

    public init(start: TimeInterval, end: TimeInterval, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }

    public func contains(_ position: TimeInterval) -> Bool {
        position >= start && position < end
    }
}

public enum VideoSubtitleParser {
    public static func cues(from contents: String, format: VideoSubtitleFormat) -> [VideoSubtitleCue] {
        switch format {
        case .srt:
            parseTimedText(contents)
        case .vtt:
            parseTimedText(contents.removingWebVTTHeader())
        case .ass:
            []
        }
    }

    public static func cueText(at position: TimeInterval, in cues: [VideoSubtitleCue]) -> String? {
        cues.first { $0.contains(position) }?.text
    }

    private static func parseTimedText(_ contents: String) -> [VideoSubtitleCue] {
        contents
            .normalizedNewlines()
            .components(separatedBy: "\n\n")
            .compactMap(parseBlock)
    }

    private static func parseBlock(_ block: String) -> VideoSubtitleCue? {
        let lines = block
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
        guard !lines.isEmpty else { return nil }

        let timingLineIndex = lines.firstIndex { $0.contains("-->") }
        guard let timingLineIndex,
              let timing = parseTimingLine(lines[timingLineIndex]) else {
            return nil
        }

        let text = lines
            .dropFirst(timingLineIndex + 1)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
            .removingInlineTags()

        guard !text.isEmpty, timing.end > timing.start else { return nil }
        return VideoSubtitleCue(start: timing.start, end: timing.end, text: text)
    }

    private static func parseTimingLine(_ line: String) -> (start: TimeInterval, end: TimeInterval)? {
        let parts = line.components(separatedBy: "-->")
        guard parts.count == 2,
              let start = parseTimestamp(parts[0]),
              let end = parseTimestamp(parts[1].split(separator: " ").first.map(String.init) ?? parts[1]) else {
            return nil
        }

        return (start, end)
    }

    private static func parseTimestamp(_ rawValue: String) -> TimeInterval? {
        let value = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let parts = value.split(separator: ":").map(String.init)
        guard parts.count == 2 || parts.count == 3 else { return nil }

        let secondsPart = parts.last ?? "0"
        let secondComponents = secondsPart.split(separator: ".", maxSplits: 1).map(String.init)
        guard let seconds = Double(secondComponents.first ?? "") else { return nil }
        let milliseconds = secondComponents.dropFirst().first.flatMap { Double("0.\($0)") } ?? 0

        if parts.count == 3 {
            guard let hours = Double(parts[0]), let minutes = Double(parts[1]) else { return nil }
            return hours * 3600 + minutes * 60 + seconds + milliseconds
        }

        guard let minutes = Double(parts[0]) else { return nil }
        return minutes * 60 + seconds + milliseconds
    }
}

private extension String {
    func normalizedNewlines() -> String {
        replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func removingWebVTTHeader() -> String {
        let normalized = normalizedNewlines()
        guard normalized.uppercased().hasPrefix("WEBVTT") else { return normalized }
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let contentStart = lines.firstIndex { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard let contentStart else { return "" }
        return lines.dropFirst(contentStart + 1).joined(separator: "\n")
    }

    func removingInlineTags() -> String {
        replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }
}
