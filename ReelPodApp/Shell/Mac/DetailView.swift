#if os(macOS)
import ReelPodCoreKit
import KernelCore
import ProviderReelPod
import ReelPodSession
import SwiftUI

/// Detail column that loads its content from plugin contributions.
struct DetailView: View {
    @ObservedObject var pluginService: PluginService
    let container: ReelPodAppContainer
    let kernel: KernelCoreContainer?

    private var contributions: [ContentContribution] {
        kernel?.contentContributions ?? []
    }

    var body: some View {
        Group {
            if contributions.isEmpty {
                ContentUnavailableView(String(localized: "No Content", bundle: .main), systemImage: "play.rectangle")
            } else {
                VStack(spacing: 0) {
                    ForEach(contributions) { contribution in
                        contribution.view
                    }
                }
            }
        }
//        .ignoresSafeArea()
    }
}
#endif
