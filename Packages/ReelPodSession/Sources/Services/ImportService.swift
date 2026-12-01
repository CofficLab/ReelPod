import Foundation

@MainActor
final class ImportService {
    let importer: VideoImporter

    init(importer: VideoImporter = VideoImporter()) {
        self.importer = importer
    }
}
