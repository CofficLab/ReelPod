import ReelPodDomain
import Foundation

public enum VideoFileConflictResolver {
    public static func uniqueDestinationURL(
        for fileName: String,
        in repositoryURL: URL,
        fileManager: FileManager = .default
    ) -> URL {
        let existingNames = existingNames(in: repositoryURL, fileManager: fileManager)
        let originalURL = URL(filePath: fileName)
        let baseName = originalURL.deletingPathExtension().lastPathComponent
        let fileExtension = originalURL.pathExtension
        var candidateName = fileName
        var index = 2

        while existingNames.contains(candidateName.lowercased()) {
            if fileExtension.isEmpty {
                candidateName = "\(baseName) \(index)"
            } else {
                candidateName = "\(baseName) \(index).\(fileExtension)"
            }
            index += 1
        }

        return repositoryURL.appendingPathComponent(candidateName)
    }

    private static func existingNames(in repositoryURL: URL, fileManager: FileManager) -> Set<String> {
        let names = (try? fileManager.contentsOfDirectory(atPath: repositoryURL.path)) ?? []
        return Set(names.map { $0.lowercased() })
    }
}
