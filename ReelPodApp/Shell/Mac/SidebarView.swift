#if os(macOS)
import ReelPodCoreKit
import KernelCore
import ProviderReelPod
import SwiftUI

/// Sidebar column that collects plugin contributions and composes the layout.
struct SidebarView: View {
    @ObservedObject var pluginService: PluginService
    let container: ReelPodAppContainer
    let kernel: KernelCoreContainer?

    @State private var selectedContributionID: String?

    private var contributions: [SidebarContribution] {
        kernel?.sidebarContributions ?? []
    }

    var body: some View {
        Group {
            if contributions.isEmpty {
                ProgressView()
            } else if contributions.count == 1, let contribution = contributions.first {
                contribution.view
            } else {
                multiPluginSidebar
            }
        }
        .onChange(of: contributions.map(\.id)) { _, _ in
            reconcileSelection()
        }
        .onAppear {
            reconcileSelection()
        }
    }

    @ViewBuilder
    private var multiPluginSidebar: some View {
        VStack(spacing: 0) {
            sidebarTabBar
            Divider()
            selectedSidebarContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var sidebarTabBar: some View {
        HStack(spacing: 0) {
            ForEach(contributions) { contribution in
                let isSelected = selectedContributionID == contribution.id

                Button {
                    selectedContributionID = contribution.id
                } label: {
                    VStack(spacing: 6) {
                        Label(contribution.title, systemImage: contribution.iconName)
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)

                        Rectangle()
                            .fill(isSelected ? Color.accentColor : Color.clear)
                            .frame(height: 2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(.bar)
    }

    @ViewBuilder
    private var selectedSidebarContent: some View {
        if let contribution = contributions.first(where: { $0.id == selectedContributionID }) {
            contribution.view
        } else {
            ContentUnavailableView(String(localized: "No Sidebar", bundle: .main), systemImage: "sidebar.left")
        }
    }

    private func reconcileSelection() {
        guard !contributions.isEmpty else {
            selectedContributionID = nil
            return
        }

        if let selectedContributionID,
           contributions.contains(where: { $0.id == selectedContributionID }) {
            return
        }

        selectedContributionID = contributions.first?.id
    }
}
#endif
