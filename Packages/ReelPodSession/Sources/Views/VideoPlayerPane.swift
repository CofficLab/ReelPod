import ReelPodDomain
import AVKit
import SwiftUI
import VLCKitSPM
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif


public struct VideoPlayerPane: View {
    let item: VideoItem?
    let state: RepositoryState
    let requestDownload: (VideoItem) -> Void
    let refreshAvailability: (VideoItem) -> Void
    let saveProgress: (VideoPlaybackProgress, VideoItem) -> Void
    let clearProgress: (VideoItem) -> Void
    let deleteVideo: (VideoItem) -> Void
    let renameVideo: (VideoItem, String) -> Void
    let toggleFavorite: (VideoItem) -> Void
    let updateTags: ([String], VideoItem) -> Void
    let updateRating: (VideoRating?, VideoItem) -> Void
    let togglePlaylistMembership: (VideoItem) -> Void
    let isInPlaylist: (VideoItem) -> Bool
    let autoPlayNext: Bool
    @Binding var playbackRate: PlaybackRate
    @Binding var playbackSkipInterval: PlaybackSkipInterval
    let playNext: (VideoItem) -> Bool
    let openLocation: (VideoItem) -> Void

    @State private var isShowingDetails = false

    public init(
        item: VideoItem?,
        state: RepositoryState,
        requestDownload: @escaping (VideoItem) -> Void,
        refreshAvailability: @escaping (VideoItem) -> Void,
        saveProgress: @escaping (VideoPlaybackProgress, VideoItem) -> Void,
        clearProgress: @escaping (VideoItem) -> Void,
        deleteVideo: @escaping (VideoItem) -> Void,
        renameVideo: @escaping (VideoItem, String) -> Void,
        toggleFavorite: @escaping (VideoItem) -> Void,
        updateTags: @escaping ([String], VideoItem) -> Void,
        updateRating: @escaping (VideoRating?, VideoItem) -> Void,
        togglePlaylistMembership: @escaping (VideoItem) -> Void,
        isInPlaylist: @escaping (VideoItem) -> Bool,
        autoPlayNext: Bool,
        playbackRate: Binding<PlaybackRate>,
        playbackSkipInterval: Binding<PlaybackSkipInterval>,
        playNext: @escaping (VideoItem) -> Bool,
        openLocation: @escaping (VideoItem) -> Void
    ) {
        self.item = item
        self.state = state
        self.requestDownload = requestDownload
        self.refreshAvailability = refreshAvailability
        self.saveProgress = saveProgress
        self.clearProgress = clearProgress
        self.deleteVideo = deleteVideo
        self.renameVideo = renameVideo
        self.toggleFavorite = toggleFavorite
        self.updateTags = updateTags
        self.updateRating = updateRating
        self.togglePlaylistMembership = togglePlaylistMembership
        self.isInPlaylist = isInPlaylist
        self.autoPlayNext = autoPlayNext
        self._playbackRate = playbackRate
        self._playbackSkipInterval = playbackSkipInterval
        self.playNext = playNext
        self.openLocation = openLocation
    }


    public var body: some View {
        Group {
            if let item {
                if item.isPlayable {
                    PlayerView(
                        item: item,
                        autoPlayNext: autoPlayNext,
                        playbackRate: $playbackRate,
                        playbackSkipInterval: $playbackSkipInterval,
                        saveProgress: saveProgress,
                        playNext: playNext
                    )
                    .navigationTitle(item.title)
                } else {
                    UnavailableVideoView(
                        item: item,
                        requestDownload: requestDownload,
                        refreshAvailability: refreshAvailability
                    )
                    .navigationTitle(item.title)
                }
            } else {
                ContentUnavailableView(
                    state.title,
                    systemImage: state.isUnavailableICloud ? "icloud.slash" : "video",
                    description: Text(state.detail)
                )
                .overlay(alignment: .bottom) {
                    if state.isUnavailableICloud {
                        Button(String(localized: "Open Settings", bundle: .module), systemImage: "gearshape") {
                            OpenSystemSettings.iCloud()
                        }
                        .buttonStyle(.borderedProminent)
                        .padding(.bottom, 20)
                    }
                }
                .accessibilityIdentifier("reelpod.playerEmptyState")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(item == nil ? 0 : 1))
        .accessibilityIdentifier("reelpod.playerPane")
        .toolbar {
            if item != nil {
                ToolbarItem {
                    Button {
                        isShowingDetails = true
                    } label: {
                        Label(String(localized: "Video Details", bundle: .module), systemImage: "info.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingDetails) {
            if let item {
                VideoDetailsView(
                    item: item,
                    clearProgress: clearProgress,
                    deleteVideo: deleteVideo,
                    renameVideo: renameVideo,
                    toggleFavorite: toggleFavorite,
                    updateTags: updateTags,
                    updateRating: updateRating,
                    togglePlaylistMembership: togglePlaylistMembership,
                    isInPlaylist: isInPlaylist,
                    openLocation: openLocation
                )
            }
        }
    }
}

private struct VideoDetailsView: View {
    let item: VideoItem
    let clearProgress: (VideoItem) -> Void
    let deleteVideo: (VideoItem) -> Void
    let renameVideo: (VideoItem, String) -> Void
    let toggleFavorite: (VideoItem) -> Void
    let updateTags: ([String], VideoItem) -> Void
    let updateRating: (VideoRating?, VideoItem) -> Void
    let togglePlaylistMembership: (VideoItem) -> Void
    let isInPlaylist: (VideoItem) -> Bool
    let openLocation: (VideoItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingProgressClear = false
    @State private var isConfirmingDelete = false
    @State private var isShowingRename = false
    @State private var isShowingTagsEditor = false
    @State private var isShowingRatingEditor = false
    @State private var renameText = ""
    @State private var tagsText = ""

    private var progressPositionLabel: String {
        "\(formatTime(item.progress.position)) / \(formatTime(item.progress.duration))"
    }

    private var playCountLabel: String {
        "\(item.progress.playCount)"
    }

    var body: some View {
        NavigationStack {
            detailsForm
                .formStyle(.grouped)
                .navigationTitle(String(localized: "Details", bundle: .module))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { doneToolbar }
        }
        .frame(minWidth: 460, minHeight: 460)
        .modifier(VideoDetailsDialogs(
            item: item,
            clearProgress: clearProgress,
            deleteVideo: deleteVideo,
            renameVideo: renameVideo,
            updateTags: updateTags,
            updateRating: updateRating,
            dismiss: dismiss,
            isConfirmingProgressClear: $isConfirmingProgressClear,
            isConfirmingDelete: $isConfirmingDelete,
            isShowingRename: $isShowingRename,
            isShowingTagsEditor: $isShowingTagsEditor,
            isShowingRatingEditor: $isShowingRatingEditor,
            renameText: $renameText,
            tagsText: $tagsText
        ))
    }

    @ToolbarContentBuilder
    private var doneToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(String(localized: "Done", bundle: .module)) { dismiss() }
        }
    }

    @ViewBuilder
    private var detailsForm: some View {
        Form {
            fileSection
            iCloudSection
            subtitlesSection
            playbackSection
            actionsSection
        }
    }

    @ViewBuilder
    private var fileSection: some View {
        Section(String(localized: "File", bundle: .module)) {
            LabeledContent(String(localized: "Name", bundle: .module), value: item.title)
            LabeledContent(String(localized: "Favorite", bundle: .module), value: item.isFavorite ? String(localized: "Yes", bundle: .module) : String(localized: "No", bundle: .module))
            LabeledContent(String(localized: "Format", bundle: .module), value: item.fileExtension.isEmpty ? "Unknown" : item.fileExtension)
            LabeledContent(String(localized: "Size", bundle: .module), value: item.formattedSize)
            LabeledContent(String(localized: "Duration", bundle: .module), value: item.formattedDuration)
            LabeledContent(String(localized: "Resolution", bundle: .module), value: item.mediaInfo?.formattedResolution ?? String(localized: "Unknown", bundle: .module))
            LabeledContent(String(localized: "Codec", bundle: .module), value: item.mediaInfo?.formattedCodec ?? String(localized: "Unknown", bundle: .module))
            LabeledContent(String(localized: "Subtitles", bundle: .module), value: item.subtitles.isEmpty ? "None" : "\(item.subtitles.count)")
            LabeledContent(String(localized: "Tags", bundle: .module), value: item.tags.isEmpty ? "None" : item.tags.joined(separator: ", "))
            LabeledContent(String(localized: "Rating", bundle: .module), value: item.rating?.title ?? String(localized: "Unrated", bundle: .module))
            LabeledContent(String(localized: "Playlist", bundle: .module), value: isInPlaylist(item) ? String(localized: "Added", bundle: .module) : String(localized: "Not added", bundle: .module))

            if let modifiedAt = item.modifiedAt {
                LabeledContent(String(localized: "Modified", bundle: .module), value: modifiedAt.formatted(date: .abbreviated, time: .shortened))
            }

            LabeledContent(String(localized: "Path", bundle: .module)) {
                Text(item.url.path)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    @ViewBuilder
    private var iCloudSection: some View {
        Section(String(localized: "iCloud", bundle: .module)) {
            LabeledContent(String(localized: "Status", bundle: .module), value: item.availability.title)
            Text(item.availability.detail)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var subtitlesSection: some View {
        if !item.subtitles.isEmpty {
            Section(String(localized: "Subtitles", bundle: .module)) {
                ForEach(item.subtitles) { subtitle in
                    LabeledContent(subtitle.url.lastPathComponent, value: subtitle.title)
                }
            }
        }
    }

    @ViewBuilder
    private var playbackSection: some View {
        Section(String(localized: "Playback", bundle: .module)) {
            LabeledContent(String(localized: "Progress", bundle: .module), value: item.progress.statusTitle ?? String(localized: "Unwatched", bundle: .module))
            LabeledContent(String(localized: "Plays", bundle: .module), value: playCountLabel)

            if item.progress.duration > 0 {
                LabeledContent(String(localized: "Position", bundle: .module), value: progressPositionLabel)
            }

            if let lastPlayedAt = item.progress.lastPlayedAt {
                LabeledContent(String(localized: "Last Played", bundle: .module), value: lastPlayedAt.formatted(date: .abbreviated, time: .shortened))
            }
        }
    }

    @ViewBuilder
    private var actionsSection: some View {
        Section {
            Button(
                item.isFavorite ? String(localized: "Remove Favorite", bundle: .module) : "Add Favorite",
                systemImage: item.isFavorite ? "star.slash" : "star"
            ) {
                toggleFavorite(item)
                dismiss()
            }

            Button(String(localized: "Show Location", bundle: .module), systemImage: "folder") {
                openLocation(item)
            }

            ShareLink(item: item.url) {
                Label(String(localized: "Share Video", bundle: .module), systemImage: "square.and.arrow.up")
            }

            Button(String(localized: "Rename Video", bundle: .module), systemImage: "pencil") {
                renameText = item.title
                isShowingRename = true
            }

            Button(String(localized: "Edit Tags", bundle: .module), systemImage: "tag") {
                tagsText = item.tags.joined(separator: ", ")
                isShowingTagsEditor = true
            }

            Button(String(localized: "Set Rating", bundle: .module), systemImage: "star") {
                isShowingRatingEditor = true
            }

            Button(
                isInPlaylist(item) ? String(localized: "Remove from Playlist", bundle: .module) : "Add to Playlist",
                systemImage: isInPlaylist(item) ? "text.badge.minus" : "text.badge.plus"
            ) {
                togglePlaylistMembership(item)
            }

            Button(String(localized: "Clear Progress", bundle: .module), systemImage: "xmark.circle", role: .destructive) {
                isConfirmingProgressClear = true
            }

            Button(String(localized: "Delete Video", bundle: .module), systemImage: "trash", role: .destructive) {
                isConfirmingDelete = true
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "0:00" }
        let total = max(Int(seconds), 0)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainingSeconds = total % 60

        if hours > 0 {
            return "\(hours):\(String(format: "%02d", minutes)):\(String(format: "%02d", remainingSeconds))"
        }

        return "\(minutes):\(String(format: "%02d", remainingSeconds))"
    }
}

private struct VideoDetailsDialogs: ViewModifier {
    let item: VideoItem
    let clearProgress: (VideoItem) -> Void
    let deleteVideo: (VideoItem) -> Void
    let renameVideo: (VideoItem, String) -> Void
    let updateTags: ([String], VideoItem) -> Void
    let updateRating: (VideoRating?, VideoItem) -> Void
    let dismiss: DismissAction
    @Binding var isConfirmingProgressClear: Bool
    @Binding var isConfirmingDelete: Bool
    @Binding var isShowingRename: Bool
    @Binding var isShowingTagsEditor: Bool
    @Binding var isShowingRatingEditor: Bool
    @Binding var renameText: String
    @Binding var tagsText: String

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                String(localized: "Clear progress for this video?", bundle: .module),
                isPresented: $isConfirmingProgressClear,
                titleVisibility: .visible
            ) {
                Button(String(localized: "Clear Progress", bundle: .module), role: .destructive) {
                    clearProgress(item)
                }
                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            }
            .confirmationDialog(
                String(localized: "Delete this video from the ReelPod repository?", bundle: .module),
                isPresented: $isConfirmingDelete,
                titleVisibility: .visible
            ) {
                Button(String(localized: "Delete Video", bundle: .module), role: .destructive) {
                    deleteVideo(item)
                    dismiss()
                }
                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("This removes the file from the repository folder. If it is stored in iCloud Drive, the deletion may sync to your other devices.", bundle: .module)
            }
            .alert(String(localized: "Rename Video", bundle: .module), isPresented: $isShowingRename) {
                TextField(String(localized: "Name", bundle: .module), text: $renameText)
                Button(String(localized: "Rename", bundle: .module)) {
                    renameVideo(item, renameText)
                    dismiss()
                }
                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("The file extension remains .\(item.url.pathExtension).", bundle: .module)
            }
            .alert(String(localized: "Edit Tags", bundle: .module), isPresented: $isShowingTagsEditor) {
                TextField(String(localized: "Tags", bundle: .module), text: $tagsText)
                Button(String(localized: "Save", bundle: .module)) {
                    updateTags(VideoTagSupport.normalizedTags(from: tagsText), item)
                }
                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("Separate tags with commas.", bundle: .module)
            }
            .confirmationDialog(
                String(localized: "Set rating for this video", bundle: .module),
                isPresented: $isShowingRatingEditor,
                titleVisibility: .visible
            ) {
                ForEach(VideoRating.allowedValues.reversed(), id: \.self) { value in
                    Button(VideoRating(value)?.title ?? "\(value) stars") {
                        updateRating(VideoRating(value), item)
                    }
                }
                Button(String(localized: "Clear Rating", bundle: .module), role: .destructive) {
                    updateRating(nil, item)
                }
                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            }
    }
}


private struct UnavailableVideoView: View {
    let item: VideoItem
    let requestDownload: (VideoItem) -> Void
    let refreshAvailability: (VideoItem) -> Void

    public var body: some View {
        VStack(spacing: 16) {
            Image(systemName: item.availability.systemImage)
                .font(.system(size: 44))
                .foregroundStyle(.white.opacity(0.9))

            Text(item.availability.title)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)

            Text(item.availability.detail)
                .font(.body)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            if item.availability == .iCloudDownloading {
                ProgressView(String(localized: "Downloading from iCloud…", bundle: .module))
                    .controlSize(.regular)
                    .tint(.white)
                    .foregroundStyle(.white)
            }

            VStack(spacing: 10) {
                if item.availability == .iCloudNotDownloaded {
                    Button(String(localized: "Download to This Device", bundle: .module), systemImage: "icloud.and.arrow.down") {
                        requestDownload(item)
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: 320)
                }

                Button(String(localized: "Check Again", bundle: .module), systemImage: "arrow.clockwise") {
                    refreshAvailability(item)
                }
                .buttonStyle(UnavailableVideoSecondaryButtonStyle())

                if item.availability == .iCloudDownloading {
                    Text("""
                    ReelPod is waiting for iCloud download progress from the system.
                    You can manage download or pause in Files/Finder.
                    """, bundle: .module)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 420)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 26)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.black.opacity(0.45))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(0.18), lineWidth: 1)
                )
        )
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct UnavailableVideoSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: 320)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.white.opacity(configuration.isPressed ? 0.16 : 0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(.white.opacity(0.65), lineWidth: 1.5)
            )
            .opacity(configuration.isPressed ? 0.9 : 1)
    }
}

private struct PlayerView: View {
    let item: VideoItem
    let autoPlayNext: Bool
    @Binding var playbackRate: PlaybackRate
    @Binding var playbackSkipInterval: PlaybackSkipInterval
    let saveProgress: (VideoPlaybackProgress, VideoItem) -> Void
    let playNext: (VideoItem) -> Bool

    @Environment(\.scenePhase) private var scenePhase
    @State private var player: AVPlayer?
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var loadTask: Task<Void, Never>?
    @State private var resourceBag = VideoPlayerResourceBag()
    @State private var isShowingFullScreen = false
    @State private var selectedSubtitleURL: URL?
    @State private var subtitleCues: [VideoSubtitleCue] = []
    @State private var currentSubtitleText: String?
    @State private var subtitleLoadError: String?
    @State private var isExternalPlaybackActive = false
    @StateObject private var playerProvider = PlayerProvider()
    @StateObject private var vlcController = VLCPlayerController()
    @State private var useVLCFallback = false
    @State private var vlcCheckTask: Task<Void, Never>?
    @State private var avCurrentTime: TimeInterval = 0

    public var body: some View {
        Group {
            if let loadError {
                ContentUnavailableView(                    String(localized: "Cannot Play Video", bundle: .module),
                    systemImage: "exclamationmark.triangle",
                    description: Text(loadError)
                )
                .accessibilityIdentifier("reelpod.playerLoadError")
            } else {
                if useVLCFallback {
                    VLCPlayerPaneView(
                        controller: vlcController,
                        subtitleText: currentSubtitleText,
                        onTogglePlay: toggleVLCPlayback,
                        onSeek: { vlcController.seek(to: $0) },
                        onSkip: { vlcSeek(by: $0) },
                        duration: vlcController.duration,
                        isPlaying: vlcController.isPlaying,
                        currentTime: vlcController.currentTime,
                        onReplay: replayVLC,
                        didFinishPlayback: playerProvider.didFinishPlayback
                    )
                } else {
                ResponsiveVideoPlayer(
                    player: player,
                    aspectRatio: item.mediaInfo?.aspectRatio,
                    subtitleText: currentSubtitleText
                )
                .overlay {
                    if isLoading {
                        ProgressView()
                            .controlSize(.large)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if player != nil, !isLoading {
                        HStack(spacing: 8) {
                            AirPlayRoutePicker()
                                .frame(width: 34, height: 34)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
                                .help(String(localized: "AirPlay", bundle: .module))
                                .accessibilityIdentifier("reelpod.airPlayRoutePicker")

                            if !item.subtitles.isEmpty {
                                subtitleMenu
                            }

                            playbackRateMenu

                            Button {
                                enterFullScreen()
                            } label: {
                                Label(String(localized: "Enter Full Screen", bundle: .module), systemImage: "arrow.up.left.and.arrow.down.right")
                            }
                            .labelStyle(.iconOnly)
                            .help(String(localized: "Enter Full Screen", bundle: .module))
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.regular)
                        .padding(14)
                    }
                }
                .overlay(alignment: .bottom) {
                    if player != nil, !isLoading, !playerProvider.didFinishPlayback {
                        VStack(spacing: 6) {
                            if isExternalPlaybackActive {
                                Label(String(localized: "Playing on AirPlay", bundle: .module), systemImage: "airplayvideo")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(.black.opacity(0.62), in: Capsule())
                                    .accessibilityIdentifier("reelpod.externalPlaybackStatus")
                                    .padding(.bottom, 2)
                            }

                            if playerProvider.duration > 0 {
                                HStack(spacing: 8) {
                                    Text(avFmt(avCurrentTime))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.7))

                                    Slider(
                                        value: Binding(
                                            get: { avCurrentTime },
                                            set: { avCurrentTime = $0 }
                                        ),
                                        in: 0 ... playerProvider.duration
                                    ) { editing in
                                        if !editing {
                                            avPlayerSeek(to: avCurrentTime)
                                        }
                                    }
                                    .tint(.white)

                                    Text(avFmt(playerProvider.duration))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.7))
                                }
                            }

                            HStack(spacing: 20) {
                                Button {
                                    skip(by: -playbackSkipInterval.seconds)
                                } label: {
                                    Image(systemName: "gobackward.10")
                                        .font(.title3)
                                }
                                .buttonStyle(.borderless)
                                .foregroundStyle(.white)
                                .accessibilityIdentifier("reelpod.skipBackwardButton")

                                Button {
                                    togglePlayback()
                                } label: {
                                    Image(systemName: player?.timeControlStatus == .playing
                                        ? "pause.circle.fill" : "play.circle.fill")
                                        .font(.largeTitle)
                                }
                                .buttonStyle(.borderless)
                                .foregroundStyle(.white)

                                Button {
                                    skip(by: playbackSkipInterval.seconds)
                                } label: {
                                    Image(systemName: "goforward.10")
                                        .font(.title3)
                                }
                                .buttonStyle(.borderless)
                                .foregroundStyle(.white)
                                .accessibilityIdentifier("reelpod.skipForwardButton")
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                        .padding(18)
                    }
                }
                .overlay {
                    if playerProvider.didFinishPlayback {
                        Button {
                            replay()
                        } label: {
                            Label(String(localized: "Replay", bundle: .module), systemImage: "gobackward")
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                }
            }
        }
        .reelPodFullScreenPlayer(
            isPresented: $isShowingFullScreen,
            title: item.title,
            player: player,
            subtitleText: currentSubtitleText
        )
        .onAppear {
            load(item)
        }
        .onDisappear {
            tearDownPlayer(persist: true)
        }
        .onChange(of: item.url) { _, _ in
            load(item)
        }
        .onReceive(NotificationCenter.default.publisher(for: .reelPodTogglePlayback)) { _ in
            togglePlayback()
        }
        .onReceive(NotificationCenter.default.publisher(for: .reelPodSkipBackward)) { _ in
            skip(by: -playbackSkipInterval.seconds)
        }
        .onReceive(NotificationCenter.default.publisher(for: .reelPodSkipForward)) { _ in
            skip(by: playbackSkipInterval.seconds)
        }
        .onChange(of: scenePhase) { _, phase in
            handleScenePhaseChange(phase)
        }
        .onChange(of: playbackRate) { _, _ in
            if useVLCFallback {
                vlcController.playbackRate = playbackRate.value
            } else {
                applyPlaybackRateIfNeeded()
            }
        }
        .onChange(of: vlcController.state) { _, newState in
            if newState == .stopped, vlcController.position >= 0.95 {
                handlePlaybackEnded()
            } else if newState == .error {
                loadError = String(localized: "Playback failed.", bundle: .module)
            }
        }
        .onChange(of: vlcController.currentTime) { _, time in
            updateSubtitleText(position: time)
            persistProgress(position: time, force: false)
        }
    }

    private var playbackRateMenu: some View {
        Menu {
            ForEach(PlaybackRate.allCases) { rate in
                Button {
                    playbackRate = rate
                } label: {
                    if rate == playbackRate {
                        Label(rate.title, systemImage: "checkmark")
                    } else {
                        Text(rate.title)
                    }
                }
            }
        } label: {
            Label(String(localized: "Playback Speed \(playbackRate.title)", bundle: .module), systemImage: "speedometer")
        }
        .labelStyle(.iconOnly)
        .help(String(localized: "Playback Speed Help \(playbackRate.title)", bundle: .module))
        .accessibilityIdentifier("reelpod.playbackRateMenu")
    }

    private var subtitleMenu: some View {
        Menu {
            Button {
                selectSubtitle(nil)
            } label: {
                if selectedSubtitleURL == nil {
                    Label(String(localized: "Off", bundle: .module), systemImage: "checkmark")
                } else {
                    Text("Off", bundle: .module)
                }
            }

            ForEach(item.subtitles) { subtitle in
                Button {
                    selectSubtitle(subtitle)
                } label: {
                    let label = "\(subtitle.title) · \(subtitle.url.lastPathComponent)"
                    if selectedSubtitleURL == subtitle.url {
                        Label(label, systemImage: "checkmark")
                    } else {
                        Text(label)
                    }
                }
                .disabled(!subtitle.format.isRenderable)
            }
        } label: {
            Label(subtitleMenuTitle, systemImage: "captions.bubble")
        }
        .labelStyle(.iconOnly)
        .help(subtitleMenuTitle)
        .accessibilityIdentifier("reelpod.subtitleMenu")
    }

    private var subtitleMenuTitle: String {
        if let selectedSubtitle {
            return String(localized: "Subtitles: \(selectedSubtitle.title)", bundle: .module)
        }

        if let subtitleLoadError {
            return String(localized: "Subtitles: \(subtitleLoadError)", bundle: .module)
        }

        return String(localized: "Subtitles: Off", bundle: .module)
    }

    private var selectedSubtitle: VideoSubtitleFile? {
        guard let selectedSubtitleURL else { return nil }
        return item.subtitles.first { $0.url == selectedSubtitleURL }
    }

    private func load(_ item: VideoItem) {
        tearDownPlayer(persist: true)
        isShowingFullScreen = false
        loadError = nil
        subtitleLoadError = nil
        currentSubtitleText = nil
        subtitleCues = []
        isExternalPlaybackActive = false
        selectedSubtitleURL = VideoSubtitleSelectionRepo().selectedSubtitleURL(for: item.url)
        if selectedSubtitleURL != nil, selectedSubtitle == nil {
            selectedSubtitleURL = nil
            VideoSubtitleSelectionRepo().setSelectedSubtitleURL(nil, for: item.url)
        }
        isLoading = true
        playerProvider.prepareSession(for: item)

        // 根据扩展名提前判断使用哪个播放引擎
        let shouldUseVLC = Self.requiresVLC(for: item.url)

        if shouldUseVLC {
            loadVLCPlayer(item)
        } else {
            loadAVPlayer(item)
        }
    }

    /// 根据文件扩展名判断是否需要使用 VLC
    private static func requiresVLC(for url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        // 这些格式 AVPlayer 支持不完善，直接使用 VLC
        let vlcPreferredFormats = ["mkv", "flv", "avi", "wmv", "webm", "rmvb", "rm", "ts"]
        return vlcPreferredFormats.contains(ext)
    }

    /// 使用 VLC 播放器加载视频
    private func loadVLCPlayer(_ item: VideoItem) {
        loadSelectedSubtitle()
        
        // 立即切换到 VLC，不显示 Loading 状态
        isLoading = false
        useVLCFallback = true
        vlcController.playbackRate = playbackRate.value
        
        // 先让 SwiftUI 渲染 VLCVideoContainerView（触发 setup），
        // 然后立即调用 play，整个过程用户只看到黑屏 → 画面
        Task {
            // 等待一个 runloop tick 让 VLCVideoContainerView 完成 setup
            try? await Task.sleep(for: .milliseconds(30))
            vlcController.play(url: item.url)
            
            // 等 VLC 开始渲染后再 seek 到上次位置
            try? await Task.sleep(for: .milliseconds(200))
            if let pos = playerProvider.resumePosition(for: item.progress) {
                vlcController.seek(to: pos)
            }
        }
    }

    /// 使用 AVPlayer 加载视频
    private func loadAVPlayer(_ item: VideoItem) {
        loadTask = Task {
            let asset = AVURLAsset(url: item.url)

            do {
                let isPlayable = try await asset.load(.isPlayable)
                guard !Task.isCancelled else { return }

                let loadedDuration = try await asset.load(.duration).seconds
                let playerItem = AVPlayerItem(asset: asset)
                let newPlayer = AVPlayer(playerItem: playerItem)
                newPlayer.allowsExternalPlayback = true
                #if os(iOS)
                newPlayer.usesExternalPlaybackWhileExternalScreenIsActive = true
                #endif
                newPlayer.defaultRate = playbackRate.value
                player = newPlayer
                resourceBag.insert {
                    newPlayer.pause()
                    newPlayer.replaceCurrentItem(with: nil)
                }
                playerProvider.setDuration(loadedDuration)
                loadSelectedSubtitle()
                seekToResumePosition(on: newPlayer, progress: item.progress)
                observeExternalPlayback(on: newPlayer)
                installTimeObserver(on: newPlayer)
                installEndObserver(for: playerItem)
                installFailureObserver(for: playerItem)
                isLoading = false

                // 保留作为最终 fallback：如果 AVPlayer 报告不可播放，切换到 VLC
                if !isPlayable {
                    scheduleVideoOutputCheck(wasPlayable: isPlayable)
                }
            } catch is CancellationError {
                return
            } catch {
                VideoPlaybackLogger.shared.log(VideoPlaybackLogger.makeAssetLoadFailure(url: item.url, error: error))
                loadError = error.localizedDescription
                isLoading = false
            }
        }
    }

    private func selectSubtitle(_ subtitle: VideoSubtitleFile?) {
        selectedSubtitleURL = subtitle?.url
        VideoSubtitleSelectionRepo().setSelectedSubtitleURL(subtitle?.url, for: item.url)
        loadSelectedSubtitle()
        updateSubtitleText(position: player?.currentTime().seconds ?? 0)
    }

    private func loadSelectedSubtitle() {
        subtitleLoadError = nil
        subtitleCues = []
        currentSubtitleText = nil

        guard let selectedSubtitle else { return }
        guard selectedSubtitle.format.isRenderable else {
            subtitleLoadError = "\(selectedSubtitle.format.title) rendering is not supported"
            return
        }

        do {
            let contents = try String(contentsOf: selectedSubtitle.url, encoding: .utf8)
            subtitleCues = VideoSubtitleParser.cues(from: contents, format: selectedSubtitle.format)
            if subtitleCues.isEmpty {
                subtitleLoadError = String(localized: "No readable cues", bundle: .module)
            }
        } catch {
            subtitleLoadError = error.localizedDescription
        }
    }

    private func replay() {
        playerProvider.markReplayStarted()
        player?.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        player?.playImmediately(atRate: playbackRate.value)
    }

    private func togglePlayback() {
        guard !isLoading, loadError == nil else { return }

        if playerProvider.didFinishPlayback {
            replay()
            return
        }

        if player?.timeControlStatus == .playing {
            player?.pause()
            persistProgress(force: true)
        } else {
            player?.playImmediately(atRate: playbackRate.value)
        }
    }

    private func applyPlaybackRateIfNeeded() {
        player?.defaultRate = playbackRate.value
        if player?.timeControlStatus == .playing {
            player?.rate = playbackRate.value
        }
    }

    private func skip(by seconds: TimeInterval) {
        guard let player, !isLoading, loadError == nil else { return }
        let current = player.currentTime().seconds
        guard current.isFinite else { return }

        let duration = playerProvider.duration
        let unclampedTarget = current + seconds
        let targetSeconds: TimeInterval

        if duration > 0, duration.isFinite {
            targetSeconds = min(max(unclampedTarget, 0), duration)
        } else {
            targetSeconds = max(unclampedTarget, 0)
        }

        let target = CMTime(seconds: targetSeconds, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
        persistProgress(position: targetSeconds, force: true)
    }

    private func avPlayerSeek(to seconds: TimeInterval) {
        guard let player, !isLoading, loadError == nil else { return }
        guard seconds.isFinite else { return }
        let target = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
        persistProgress(position: seconds, force: true)
    }

    private func avFmt(_ s: TimeInterval) -> String {
        guard s.isFinite, s >= 0 else { return "0:00" }
        let t = Int(s)
        let h = t / 3600
        let m = (t % 3600) / 60
        let sec = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    private func enterFullScreen() {
        #if os(macOS)
        NSApp.keyWindow?.toggleFullScreen(nil)
        #else
        isShowingFullScreen = true
        #endif
    }

    private func handleScenePhaseChange(_ phase: ScenePhase) {
        let event: PlaybackLifecycleEvent
        switch phase {
        case .active:
            event = .active
        case .inactive:
            event = .inactive
        case .background:
            event = .background
        @unknown default:
            event = .inactive
        }

        guard PlaybackLifecyclePolicy.shared.action(for: event) == .pauseAndPersist else {
            return
        }

        player?.pause()
        persistProgress(force: true)
    }

    private func seekToResumePosition(on player: AVPlayer, progress: VideoPlaybackProgress) {
        guard let position = playerProvider.resumePosition(for: progress) else { return }
        let target = CMTime(seconds: position, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func installTimeObserver(on player: AVPlayer) {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        let observer = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            Task { @MainActor in
                avCurrentTime = time.seconds
                updateSubtitleText(position: time.seconds)
                persistProgress(position: time.seconds, force: false)
            }
        }
        resourceBag.insert { player.removeTimeObserver(observer) }
    }

    private func observeExternalPlayback(on player: AVPlayer) {
        isExternalPlaybackActive = player.isExternalPlaybackActive
        let observation = player.observe(\.isExternalPlaybackActive, options: [.initial, .new]) { _, change in
            Task { @MainActor in
                isExternalPlaybackActive = change.newValue ?? false
            }
        }
        resourceBag.insert { observation.invalidate() }
    }

    private func updateSubtitleText(position: TimeInterval) {
        guard position.isFinite, !subtitleCues.isEmpty else {
            currentSubtitleText = nil
            return
        }

        currentSubtitleText = VideoSubtitleParser.cueText(at: position, in: subtitleCues)
    }

    private func installEndObserver(for playerItem: AVPlayerItem) {
        let observer = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { _ in
            Task { @MainActor in
                handlePlaybackEnded()
            }
        }
        resourceBag.insert { NotificationCenter.default.removeObserver(observer) }
    }

    private func installFailureObserver(for playerItem: AVPlayerItem) {
        let observer = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { notification in
            let message = (notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)?
                .localizedDescription

            Task { @MainActor in
                let entry = VideoPlaybackErrorLog(
                    kind: .decodeFailed,
                    url: item.url,
                    message: message ?? String(localized: "Playback failed while decoding or rendering this video.", bundle: .module)
                )
                VideoPlaybackLogger.shared.log(entry)
                loadError = entry.message
                player?.pause()
                persistProgress(force: true)
            }
        }
        resourceBag.insert { NotificationCenter.default.removeObserver(observer) }
    }

    private func handlePlaybackEnded() {
        persistProgress(position: playerProvider.duration, force: true)

        if autoPlayNext, playNext(item) {
            return
        }

        playerProvider.markPlaybackFinished()
    }

    private func persistProgress(position: TimeInterval? = nil, force: Bool) {
        let currentPosition = position ?? player?.currentTime().seconds ?? playerProvider.latestProgress.position
        guard let progress = playerProvider.progressSnapshot(position: currentPosition, force: force) else {
            return
        }

        saveProgress(progress, item)
    }

    // MARK: - VLC Helpers

    private func toggleVLCPlayback() {
        if vlcController.isPlaying {
            vlcController.pause()
            persistProgress(force: true)
        } else {
            vlcController.play(url: item.url)
        }
    }

    private func vlcSeek(by seconds: TimeInterval) {
        let target = max(0, vlcController.currentTime + seconds)
        vlcController.seek(to: target)
        persistProgress(position: target, force: true)
    }

    private func replayVLC() {
        playerProvider.markReplayStarted()
        vlcController.seek(to: 0)
        vlcController.play(url: item.url)
    }

    // MARK: - VLC Fallback

    /// Checks if AVPlayer failed to produce video output and falls back to VLC.
    /// Only triggers for files where AVFoundation reported `isPlayable == false`.
    private func scheduleVideoOutputCheck(wasPlayable: Bool) {
        // If AVFoundation said the file is playable, trust it — no VLC fallback needed.
        guard !wasPlayable else { return }

        vlcCheckTask?.cancel()
        vlcCheckTask = Task {
            // Wait briefly for AVPlayer to attempt playback.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }

            await MainActor.run {
                switchToVLC()
            }
        }
    }

    /// Switches playback from AVPlayer to VLCKit.
    private func switchToVLC() {
        guard !useVLCFallback else { return }

        // Stop AVPlayer
        player?.pause()
        vlcCheckTask?.cancel()
        vlcCheckTask = nil

        // Switch to VLC
        useVLCFallback = true
        vlcController.playbackRate = playbackRate.value

        // Preserve current playback position
        let resumePos = player?.currentTime().seconds ?? playerProvider.resumePosition(for: item.progress)
        player = nil

        // Give SwiftUI a tick to render the VLC view, then start playback.
        Task {
            try? await Task.sleep(for: .milliseconds(200))
            vlcController.play(url: item.url)
            if let pos = resumePos {
                try? await Task.sleep(for: .seconds(1))
                vlcController.seek(to: pos)
            }
        }
    }

    private func tearDownPlayer(persist: Bool) {
        loadTask?.cancel()
        loadTask = nil
        vlcCheckTask?.cancel()
        vlcCheckTask = nil

        if persist {
            persistProgress(force: true)
        }

        isShowingFullScreen = false
        resourceBag.tearDown()
        resourceBag = VideoPlayerResourceBag()
        player = nil
        currentSubtitleText = nil
        isExternalPlaybackActive = false
        vlcController.stop()
        useVLCFallback = false
    }
}

#if os(iOS)
private struct AirPlayRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.prioritizesVideoDevices = true
        view.tintColor = .white
        view.activeTintColor = .systemBlue
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
#elseif os(macOS)
private struct AirPlayRoutePicker: NSViewRepresentable {
    func makeNSView(context: Context) -> AVRoutePickerView {
        AVRoutePickerView()
    }

    func updateNSView(_ nsView: AVRoutePickerView, context: Context) {}
}
#endif

private struct FullScreenPlayerView: View {
    let title: String
    let player: AVPlayer?
    let subtitleText: String?
    let dismiss: () -> Void

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black
                .ignoresSafeArea()

            ResponsiveVideoPlayer(player: player, aspectRatio: nil, subtitleText: subtitleText)
                .ignoresSafeArea()

            Button {
                dismiss()
            } label: {
                Label(String(localized: "Exit Full Screen", bundle: .module), systemImage: "arrow.down.right.and.arrow.up.left")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.cancelAction)
            .help(String(localized: "Exit Full Screen", bundle: .module))
            .padding(18)
        }
        .navigationTitle(title)
        #if os(iOS)
        .statusBarHidden(true)
        #endif
    }
}

private struct ResponsiveVideoPlayer: View {
    let player: AVPlayer?
    let aspectRatio: Double?
    let subtitleText: String?

    public var body: some View {
        GeometryReader { proxy in
            let container = proxy.size
            let fittedSize = fittedVideoSize(in: container)

            ZStack {
                Color.black

                VideoPlayer(player: player)
                    .frame(width: fittedSize.width, height: fittedSize.height)

                if let subtitleText, !subtitleText.isEmpty {
                    SubtitleOverlay(text: subtitleText)
                        .frame(width: fittedSize.width)
                        .padding(.bottom, 72)
                        .frame(width: fittedSize.width, height: fittedSize.height, alignment: .bottom)
                }
            }
            .frame(width: container.width, height: container.height)
        }
    }

    private func fittedVideoSize(in container: CGSize) -> CGSize {
        guard let aspectRatio, aspectRatio.isFinite, aspectRatio > 0,
              container.width > 0, container.height > 0 else {
            return container
        }

        let containerRatio = Double(container.width / container.height)
        if containerRatio > aspectRatio {
            return CGSize(width: container.height * CGFloat(aspectRatio), height: container.height)
        }

        return CGSize(width: container.width, height: container.width / CGFloat(aspectRatio))
    }
}

private struct SubtitleOverlay: View {
    let text: String

    public var body: some View {
        Text(text)
            .font(.headline)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 8))
            .shadow(radius: 2)
            .padding(.horizontal, 18)
            .accessibilityIdentifier("reelpod.subtitleOverlay")
    }
}

/// A complete VLC-backed player pane with custom controls.
private struct VLCPlayerPaneView: View {
    @ObservedObject var controller: VLCPlayerController
    let subtitleText: String?
    let onTogglePlay: () -> Void
    let onSeek: (TimeInterval) -> Void
    let onSkip: (TimeInterval) -> Void
    let duration: TimeInterval
    let isPlaying: Bool
    let currentTime: TimeInterval
    let onReplay: () -> Void
    let didFinishPlayback: Bool

    var body: some View {
        ZStack {
            Color.black

            VLCVideoContainerView(controller: controller)

            if let subtitleText, !subtitleText.isEmpty {
                SubtitleOverlay(text: subtitleText)
                    .padding(.bottom, 80)
            }
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(PlaybackRate.allCases) { rate in
                        Button(rate.title) { controller.playbackRate = rate.value }
                    }
                } label: {
                    Image(systemName: "speedometer")
                }
                .labelStyle(.iconOnly)

                Button {
                    #if os(macOS)
                    NSApp.keyWindow?.toggleFullScreen(nil)
                    #endif
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            .padding(14)
        }
        .overlay(alignment: .bottom) {
            if !didFinishPlayback {
                VStack(spacing: 6) {
                    if duration > 0 {
                        HStack(spacing: 8) {
                            Text(fmt(currentTime))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.7))
                            Slider(value: Binding(
                                get: { currentTime },
                                set: { onSeek($0) }
                            ), in: 0...duration)
                            .tint(.white)
                            Text(fmt(duration))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }

                    HStack(spacing: 20) {
                        Button { onSkip(-15) } label: {
                            Image(systemName: "gobackward").font(.title3)
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.white)

                        Button { onTogglePlay() } label: {
                            Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.largeTitle)
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.white)

                        Button { onSkip(15) } label: {
                            Image(systemName: "goforward").font(.title3)
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                .padding(18)
            }
        }
        .overlay {
            if didFinishPlayback {
                Button(action: onReplay) {
                    Label(String(localized: "Replay", bundle: .module), systemImage: "gobackward")
                        .font(.headline)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func fmt(_ s: TimeInterval) -> String {
        guard s.isFinite, s >= 0 else { return "0:00" }
        let t = Int(s); let h = t / 3600; let m = (t % 3600) / 60; let sec = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}

private extension VideoSubtitleFormat {
    var isRenderable: Bool {
        switch self {
        case .srt, .vtt:
            true
        case .ass:
            false
        }
    }
}

private extension View {
    @ViewBuilder
    func reelPodFullScreenPlayer(
        isPresented: Binding<Bool>,
        title: String,
        player: AVPlayer?,
        subtitleText: String?
    ) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented) {
            FullScreenPlayerView(
                title: title,
                player: player,
                subtitleText: subtitleText,
                dismiss: {
                    isPresented.wrappedValue = false
                }
            )
        }
        #else
        self
        #endif
    }
}
