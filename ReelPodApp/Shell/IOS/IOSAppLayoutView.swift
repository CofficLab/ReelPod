#if os(iOS)
import SwiftUI

/// Main app layout — uses TabView for iOS bottom navigation.
///
/// Composes the app's three primary tabs (Repository, Playback, Settings),
/// each backed by plugin-injected views accessed through the kernel.
public struct AppLayoutView: View {
    @ObservedObject var container: ReelPodAppContainer
    @State private var selectedTab: AppTab = .repository
    @State private var navigationPath: [AppNavigationTarget] = []

    public init(container: ReelPodAppContainer) {
        self._container = ObservedObject(wrappedValue: container)
    }

    public var body: some View {
        TabView(selection: $selectedTab) {
            // Repository Tab - uses plugin-injected sidebar views via kernel
            NavigationStack(path: $navigationPath) {
                RepositoryView(container: container)
                    .navigationDestination(for: AppNavigationTarget.self) { _ in
                        PlaybackView(container: container)
                    }
            }
            .tabItem {
                Label(AppTab.repository.title, systemImage: AppTab.repository.systemImage)
                    .accessibilityIdentifier("reelpod.tab.repository")
            }
            .tag(AppTab.repository)

            // Playback Tab - uses plugin-injected content views via kernel
            PlaybackView(container: container)
            .tabItem {
                Label(AppTab.playback.title, systemImage: AppTab.playback.systemImage)
                    .accessibilityIdentifier("reelpod.tab.playback")
            }
                .tag(AppTab.playback)

            // Settings Tab - uses plugin-contributed settings tabs via kernel
            SettingsView(container: container)
            .tabItem {
                Label(AppTab.settings.title, systemImage: AppTab.settings.systemImage)
                    .accessibilityIdentifier("reelpod.tab.settings")
            }
                .tag(AppTab.settings)
        }
    }
}
#endif
