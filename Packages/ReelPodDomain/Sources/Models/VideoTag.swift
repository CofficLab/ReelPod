import Foundation

public enum VideoTagSupport {
    public static func normalizedTags(from text: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",，;；\n")
        return text
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .reduce(into: [String]()) { tags, tag in
                guard !tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) else {
                    return
                }
                tags.append(tag)
            }
    }
}
