import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct VideoFileConflictResolverTests {
    @Test
    func uniqueDestinationTreatsCaseDifferencesAsConflicts() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        FileManager.default.createFile(
            atPath: root.appendingPathComponent("Lesson.mp4").path,
            contents: Data("video".utf8)
        )

        let destinationURL = VideoFileConflictResolver.uniqueDestinationURL(
            for: "lesson.mp4",
            in: root
        )

        #expect(destinationURL.lastPathComponent == "lesson 2.mp4")
    }

    @Test
    func uniqueDestinationSkipsExistingNumberedNames() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        FileManager.default.createFile(atPath: root.appendingPathComponent("Lesson.mp4").path, contents: Data())
        FileManager.default.createFile(atPath: root.appendingPathComponent("Lesson 2.mp4").path, contents: Data())

        let destinationURL = VideoFileConflictResolver.uniqueDestinationURL(
            for: "Lesson.mp4",
            in: root
        )

        #expect(destinationURL.lastPathComponent == "Lesson 3.mp4")
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReelPodVideoFileConflictResolverTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
