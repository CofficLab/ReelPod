import ReelPodDomain
import ReelPodSession
import SwiftUI

/// Full-screen playback surface with optional queue list for multi-video contexts.
struct PlaybackScreenView: View {
    @ObservedObject var session: ReelPodViewModel

    var body: some View {
        VStack(spacing: 0) {
            PlaybackDetailView(session: session)
                .ignoresSafeArea(edges: .bottom)

            if session.playbackQueue.count > 1 {
                queueList
            }
        }
        .navigationTitle(session.playbackQueueTitle ?? session.selection?.title ?? "")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    session.selectPreviousPlayableVideo()
                } label: {
                    Label(String(localized: "Previous", bundle: .module), systemImage: "backward.fill")
                }
                .disabled(!session.canSelectPreviousPlayableVideo)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    session.selectNextPlayableVideo()
                } label: {
                    Label(String(localized: "Next", bundle: .module), systemImage: "forward.fill")
                }
                .disabled(!session.canSelectNextPlayableVideo)
            }
            #endif
        }
        .onDisappear {
            session.stopPlayback()
        }
    }

    private var queueList: some View {
        VStack(spacing: 0) {
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(session.playbackQueueItems.enumerated()), id: \.element.id) { index, item in
                        PlaybackQueueRow(
                            item: item,
                            index: index,
                            isPlaying: session.selection?.url == item.url,
                            onTap: { session.play(url: item.url) }
                        )
                    }
                }
            }
        }
        .frame(height: 200)
        .background(.regularMaterial)
    }
}

private struct PlaybackQueueRow: View {
    let item: VideoItem
    let index: Int
    let isPlaying: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text("\(index + 1)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.subheadline)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(item.formattedSize)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isPlaying {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(.tint)
                        .symbolEffect(.variableColor.iterative)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(isPlaying ? Color.accentColor.opacity(0.1) : Color.clear)
        }
        .buttonStyle(.plain)
    }
}
