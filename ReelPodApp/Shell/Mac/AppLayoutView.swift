#if os(macOS)
import ReelPodCoreKit
import ReelPodDomain
import KernelCore
import ProviderReelPod
import ReelPodSession
import SwiftUI

/// Main app layout — composed from Factory-level views.
public struct AppLayoutView: View {
    @ObservedObject var container: ReelPodAppContainer
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var session: ReelPodViewModel { container.session }

    private var toolbarContributions: [ToolbarContribution] {
        guard let kernel = container.kernel else { return [] }
        return kernel.toolbarContributions
    }

    public init(container: ReelPodAppContainer) {
        self._container = ObservedObject(wrappedValue: container)
    }

    public var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(
                pluginService: container.pluginService,
                container: container,
                kernel: container.kernel
            )
        } detail: {
            DetailView(
                pluginService: container.pluginService,
                container: container,
                kernel: container.kernel
            )
        }
        .navigationSplitViewStyle(.balanced)
        .navigationTitle(container.playbackTitle.isEmpty ? "ReelPod" : container.playbackTitle)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ForEach(toolbarContributions) { contribution in
                    contribution.makeView()
                }
            }
        }
    }
}
#endif
