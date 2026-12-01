#if os(iOS)
import ProviderSettingView
import SwiftUI

/// iOS settings presentation over the shared plugin-contributed entries.
///
/// On iPad this shows a sidebar + detail NavigationSplitView.
/// On iPhone it shows a list of settings that navigates into detail.
struct SettingsView: View {
    @ObservedObject var container: ReelPodAppContainer

    private var settingsProvider: DefaultSettingViewProviding? {
        container.kernel?.resolveProvider((any SettingViewProviding).self) as? DefaultSettingViewProviding
    }

    var body: some View {
        Group {
            if let settingsProvider, !settingsProvider.entries.isEmpty {
                SettingsTabList(provider: settingsProvider)
            } else {
                ContentUnavailableView(
                    String(localized: "No Settings", bundle: .main),
                    systemImage: "gear",
                    description: Text(String(localized: "No plugins have contributed settings tabs.", bundle: .main))
                )
            }
        }
        // 标签页内容通过 @EnvironmentObject 读取共享会话（与 macOS 设置窗口一致）。
        .environmentObject(container.session)
    }
}

/// List of settings tabs that pushes into the detail view.
@MainActor
private struct SettingsTabList: View {
    let provider: DefaultSettingViewProviding
    @State private var entries: [SettingEntryItem] = []
    @State private var observerHandle: (any SettingViewObserverHandle)?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(entries) { item in
                        NavigationLink {
                            item.makeDetailView()
                        } label: {
                            Label(item.title, systemImage: item.systemImage)
                        }
                        .accessibilityIdentifier("reelpod.setting.\(item.id)")
                    }
                } header: {
                    Text(String(localized: "Settings", bundle: .main))
                }
            }
            .accessibilityIdentifier("reelpod.settingsList")
            .navigationTitle(String(localized: "Settings", bundle: .main))
        }
        .onAppear(perform: startObserving)
        .onDisappear(perform: stopObserving)
    }

    private func startObserving() {
        entries = provider.entries
        observerHandle?.cancel()
        observerHandle = provider.addSettingViewObserver { event in
            guard case .entriesChanged = event else { return }
            entries = provider.entries
        }
    }

    private func stopObserving() {
        observerHandle?.cancel()
        observerHandle = nil
    }
}
#endif
