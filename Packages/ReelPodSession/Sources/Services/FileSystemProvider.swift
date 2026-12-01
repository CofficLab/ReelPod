import ReelPodDomain
import Foundation

protocol FileSystemProviding {
    func fileExists(at url: URL) -> Bool
    func contentsOfDirectory(at url: URL) throws -> [String]
    func createDirectory(at url: URL, withIntermediateDirectories: Bool) throws
    func moveItem(at sourceURL: URL, to destinationURL: URL) throws
    func removeItem(at url: URL) throws
    func startDownloadingUbiquitousItem(at url: URL) throws
}

struct DefaultFileSystemProvider: FileSystemProviding {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func fileExists(at url: URL) -> Bool {
        fileManager.fileExists(atPath: url.path)
    }

    func contentsOfDirectory(at url: URL) throws -> [String] {
        try fileManager.contentsOfDirectory(atPath: url.path)
    }

    func createDirectory(at url: URL, withIntermediateDirectories: Bool) throws {
        try fileManager.createDirectory(at: url, withIntermediateDirectories: withIntermediateDirectories)
    }

    func moveItem(at sourceURL: URL, to destinationURL: URL) throws {
        try fileManager.moveItem(at: sourceURL, to: destinationURL)
    }

    func removeItem(at url: URL) throws {
        try fileManager.removeItem(at: url)
    }

    func startDownloadingUbiquitousItem(at url: URL) throws {
        try fileManager.startDownloadingUbiquitousItem(at: url)
    }
}
