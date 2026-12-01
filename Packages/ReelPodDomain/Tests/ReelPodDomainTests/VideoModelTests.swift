import Foundation
import Testing
@testable import ReelPodDomain

struct VideoModelTests {
    @Test
    func stableIDComputationIsDeterministic() {
        let modifiedAt = Date(timeIntervalSince1970: 1000)
        let relativePath = "Course/Intro.mp4"
        let size: Int64 = 2048

        let id1 = VideoModel.stableID(for: relativePath, size: size, modifiedAt: modifiedAt)
        let id2 = VideoModel.stableID(for: relativePath, size: size, modifiedAt: modifiedAt)

        #expect(id1 == id2)
        #expect(id1.hasPrefix("video:path:"))
    }

    @Test
    func stableIDDiffersWhenSizeChanges() {
        let modifiedAt = Date(timeIntervalSince1970: 1000)
        let relativePath = "Course/Intro.mp4"

        let id1 = VideoModel.stableID(for: relativePath, size: 2048, modifiedAt: modifiedAt)
        let id2 = VideoModel.stableID(for: relativePath, size: 4096, modifiedAt: modifiedAt)

        #expect(id1 != id2)
    }

    @Test
    func stableIDHandlesNilModifiedAt() {
        let id = VideoModel.stableID(for: "test.mp4", size: 1024, modifiedAt: nil)

        #expect(id.contains("modified:unknown"))
    }

    @Test
    func relativePathExtractsFromURL() {
        let root = URL(filePath: "/repo")
        let url = root.appending(path: "Family/Clip.MOV")

        let relative = VideoModel.relativePath(for: url, repositoryURL: root)

        #expect(relative == "Family/Clip.MOV")
    }

    @Test
    func relativePathFallsBackToFilenameWhenOutsideRoot() {
        let root = URL(filePath: "/repo")
        let url = URL(filePath: "/other/File.mp4")

        let relative = VideoModel.relativePath(for: url, repositoryURL: root)

        #expect(relative == "File.mp4")
    }

    @Test
    func relativePathNormalizesTrailingSlash() {
        let root1 = URL(filePath: "/repo")
        let root2 = URL(filePath: "/repo/")
        let url = root1.appending(path: "test.mp4")

        let relative1 = VideoModel.relativePath(for: url, repositoryURL: root1)
        let relative2 = VideoModel.relativePath(for: url, repositoryURL: root2)

        #expect(relative1 == relative2)
    }
}
