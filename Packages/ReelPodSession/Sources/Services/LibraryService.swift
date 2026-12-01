import Foundation
import SwiftData

@MainActor
final class LibraryService {
    let videoRepo: VideoRepo
    let libraryProvider: LibraryProvider
    let availabilityResolver: VideoAvailabilityResolver

    init(
        videoRepo: VideoRepo,
        libraryProvider: LibraryProvider = LibraryProvider(),
        availabilityResolver: VideoAvailabilityResolver = VideoAvailabilityResolver()
    ) {
        self.videoRepo = videoRepo
        self.libraryProvider = libraryProvider
        self.availabilityResolver = availabilityResolver
    }
}
