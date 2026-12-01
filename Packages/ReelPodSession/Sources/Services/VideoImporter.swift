import ReelPodDomain
import Foundation

struct VideoImporter {
    func importVideos(from sourceURLs: [URL], to repositoryURL: URL) async throws -> Int {
        try await Task.detached(priority: .utility) {
            let fileManager = FileManager.default
            var importedCount = 0

            for sourceURL in sourceURLs where VideoFileSupport.isSupported(sourceURL) {
                try Task.checkCancellation()

                let didAccess = sourceURL.startAccessingSecurityScopedResource()
                defer {
                    if didAccess {
                        sourceURL.stopAccessingSecurityScopedResource()
                    }
                }

                let destinationURL = VideoFileConflictResolver.uniqueDestinationURL(
                    for: sourceURL.lastPathComponent,
                    in: repositoryURL,
                    fileManager: fileManager
                )

                if sourceURL.standardizedFileURL == destinationURL.standardizedFileURL {
                    continue
                }

                try fileManager.copyItem(at: sourceURL, to: destinationURL)
                importedCount += 1
            }

            if importedCount == 0 {
                throw VideoImportError.noSupportedVideos
            }

            return importedCount
        }.value
    }

}

enum VideoImportError: LocalizedError {
    case noSupportedVideos

    var errorDescription: String? {
        switch self {
        case .noSupportedVideos:
            String(localized: "No supported video files were selected.", bundle: .module)
        }
    }
}
