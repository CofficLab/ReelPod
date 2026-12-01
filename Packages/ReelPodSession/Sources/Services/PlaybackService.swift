import Foundation
import SwiftData

@MainActor
final class PlaybackService {
    let progressRepo: VideoProgressRepo
    let subtitleSelectionRepo: VideoSubtitleSelectionRepo
    let playlistRepo: VideoPlaylistRepo

    init(context: ModelContext) {
        self.progressRepo = VideoProgressRepo(context: context)
        self.subtitleSelectionRepo = VideoSubtitleSelectionRepo()
        self.playlistRepo = VideoPlaylistRepo()
    }
}
