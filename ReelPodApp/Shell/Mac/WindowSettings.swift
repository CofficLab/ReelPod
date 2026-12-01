#if os(macOS)
import KernelCore
import LumiFactory
import ProviderSettingView
import ProviderStorage
import ReelPodCoreKit
import ReelPodSession
import SwiftUI

/// 设置窗口根视图：引导器三态 → 加载 / 失败 / 设置内容。
struct ReelPodSettingsRootView: View {
    @ObservedObject var bootstrapper: KernelBootstrapper

    var body: some View {
        switch bootstrapper.state {
        case .idle, .booting:
            SettingsLoadingView()
        case .failed(let report):
            HostBootstrapFailureView(
                failure: report,
                appName: bootstrapper.manifest.identity.appName,
                dataDirectory: DefaultStorageProvider.makeDefaultDataRootDirectory(),
                onRetry: { await bootstrapper.retry() }
            )
        case .ready(let kernel):
            SettingsWindow(kernel: kernel)
                .id(ObjectIdentifier(kernel))
        }
    }
}

/// ReelPod settings window hosted by the shared settings-view plugin.
public struct SettingsWindow: View {
    private let kernel: KernelCoreContainer

    public init(kernel: KernelCoreContainer) {
        self.kernel = kernel
    }

    public var body: some View {
        SettingsContentView(kernel: kernel)
    }
}

struct SettingsLoadingView: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
            Text(String(localized: "Loading…", bundle: .main))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SettingsContentView: View {
    private let kernel: KernelCoreContainer
    @State private var container: ReelPodAppContainer?
    @State private var initializationError: Error?
    @State private var isInitializing = true

    init(kernel: KernelCoreContainer) {
        self.kernel = kernel
    }

    private var settingsProvider: (any SettingViewProviding)? {
        kernel.resolveProvider((any SettingViewProviding).self)
    }

    var body: some View {
        Group {
            if settingsProvider == nil {
                SettingsUnavailableView(missingServices: ["Settings"])
            } else if isInitializing {
                SettingsLoadingView()
            } else if let container {
                settingsBody(container: container)
            } else if let initializationError {
                SettingsUnavailableView(missingServices: [initializationError.localizedDescription])
            } else {
                SettingsLoadingView()
            }
        }
        .frame(minWidth: 960, minHeight: 520)
        .accessibilityIdentifier("reelpod.settingsWindow")
        .task { await initializeContainer() }
    }

    private func initializeContainer() async {
        do {
            container = try ReelPodAssembly.sharedAppContainer(kernel: kernel)
        } catch {
            initializationError = error
        }
        isInitializing = false
    }

    private func settingsBody(container: ReelPodAppContainer) -> some View {
        guard let settingsProvider else {
            return AnyView(SettingsUnavailableView(missingServices: ["Settings"]))
        }

        let settingsView = AnyView(
            settingsProvider.makeSettingView()
                .environmentObject(container.session)
                .onReceive(NotificationCenter.default.publisher(
                    for: SettingViewNavigation.openSettingsNotification
                )) { notification in
                    guard let entryID = notification.userInfo?[SettingViewNavigation.entryIDUserInfoKey] as? String,
                          settingsProvider.entries.contains(where: { $0.id == entryID }) else { return }
                    settingsProvider.selectEntry(id: entryID)
                }
        )

        // 主题体系向 BookletMaker 看齐：设置窗口由主题感知包装包裹，
        // 首帧即应用选中主题，切换主题时实时刷新 LumiUI 桥接。
        return ReelPodThemeBridging.themed(settingsView, kernel: kernel)
    }
}

struct SettingsUnavailableView: View {
    let missingServices: [String]

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text(String(localized: "Settings Unavailable", bundle: .main))
                .font(.headline)

            Text(String(format: String(localized: "Missing required services:\n%@", bundle: .main), missingServices.joined(separator: ", ")))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
#endif
