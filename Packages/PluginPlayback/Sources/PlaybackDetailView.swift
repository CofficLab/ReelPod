import ReelPodDomain
import ReelPodSession
import SwiftUI

/// Bridges the session-owned player view into the plugin contribution point.
struct PlaybackDetailView: View {
    @ObservedObject var session: ReelPodViewModel

    var body: some View {
        VideoPlayerPane(
            item: session.selection,
            state: session.state,
            requestDownload: session.requestDownload,
            refreshAvailability: session.refreshAvailability,
            saveProgress: session.saveProgress,
            clearProgress: session.clearProgress,
            deleteVideo: session.deleteVideo,
            renameVideo: session.renameVideo,
            toggleFavorite: session.toggleFavorite,
            updateTags: session.updateTags,
            updateRating: session.updateRating,
            togglePlaylistMembership: session.togglePlaylistMembership,
            isInPlaylist: session.isInPlaylist,
            autoPlayNext: session.isAutoPlayNextEnabled,
            playbackRate: $session.playbackRate,
            playbackSkipInterval: $session.playbackSkipInterval,
            playNext: session.selectNextPlayableVideo,
            openLocation: session.openLocation
        )
    }
}
