#if os(iOS)
import ProviderReelPod
import SwiftUI

/// View that composites all plugin-contributed playback/content views.
///
/// - If no plugin contributes: shows an empty placeholder.
/// - If a single plugin contributes: renders its view directly.
/// - If multiple plugins contribute: wraps their views in a VStack.
struct PlaybackView: View {
    @ObservedObject var container: ReelPodAppContainer

    private var contentContributions: [ContentContribution] {
        container.kernel?.contentContributions ?? []
    }

    /// Whether any content is currently being played.
    private var isPlaybackActive: Bool {
        container.kernel?.playback?.currentItemURL != nil
    }

    var body: some View {
        Group {
            if contentContributions.isEmpty {
                emptyPlaybackView
            } else if contentContributions.count == 1 {
                contentContributions[0].view
            } else {
                VStack(spacing: 0) {
                    ForEach(contentContributions) { contribution in
                        contribution.view
                    }
                }
            }
        }
        .accessibilityIdentifier("reelpod.playback")
        .accessibilityValue(container.playbackTitle)
    }

    /// Empty state shown when no playback plugin has contributed a view.
    private var emptyPlaybackView: some View {
        VStack(spacing: 16) {
            Image(systemName: isPlaybackActive ? "play.rectangle" : "play.slash")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            Text(emptyTitle)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(emptyDescription)
                .font(.callout)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyTitle: String {
        if isPlaybackActive {
            return String(localized: "Playback Plugin Missing", bundle: .main)
        } else {
            return String(localized: "No Playback View", bundle: .main)
        }
    }

    private var emptyDescription: String {
        if isPlaybackActive {
            return String(localized: "A video is ready but no playback plugin is registered.", bundle: .main)
        } else {
            return String(localized: "No plugins have contributed playback views. Select a video from the Repository tab to start playback.", bundle: .main)
        }
    }
}
#endif
