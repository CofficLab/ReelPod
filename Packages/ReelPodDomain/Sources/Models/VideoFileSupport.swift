import Foundation
import UniformTypeIdentifiers

public enum VideoFileSupport {
    public static let supportedExtensions: Set<String> = [
        "3gp", "avi", "m4v", "mkv", "mov", "mp4", "mpeg", "mpg", "webm"
    ]

    public static let importContentTypes: [UTType] = {
        let extensionTypes = supportedExtensions.compactMap { UTType(filenameExtension: $0) }
        return Array(Set([.movie, .video, .mpeg4Movie, .quickTimeMovie] + extensionTypes))
    }()

    public static func isSupported(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }
}
