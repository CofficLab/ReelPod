#if os(iOS)
import ProviderReelPod
import SwiftUI

/// View that composites all plugin-contributed sidebar views.
/// If multiple plugins contribute, their views are wrapped in a VStack.
struct RepositoryView: View {
    @ObservedObject var container: ReelPodAppContainer

    private var sidebarContributions: [SidebarContribution] {
        container.kernel?.sidebarContributions ?? []
    }

    var body: some View {
        Group {
            if sidebarContributions.isEmpty {
                ContentUnavailableView(
                    String(localized: "No Repository Views", bundle: .main),
                    systemImage: "folder.badge.questionmark",
                    description: Text(String(localized: "No plugins have contributed repository views.", bundle: .main))
                )
            } else if sidebarContributions.count == 1 {
                // Single contribution - render directly
                sidebarContributions[0].view
            } else {
                // Multiple contributions - wrap in VStack
                VStack(spacing: 0) {
                    ForEach(sidebarContributions) { contribution in
                        contribution.view
                    }
                }
            }
        }
        .onChange(of: container.kernel?.playback?.currentItemURL) { _, newURL in
            // Video playback state change observed.
            // Navigation is handled by the parent NavigationStack via AppNavigationTarget.
            _ = newURL
        }
    }
}
#endif
