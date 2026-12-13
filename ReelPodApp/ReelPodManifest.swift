import KernelCore
import LumiFactory
import PluginAbout
import PluginPluginManager
import PluginReelPodStorage
import PluginSettingGeneral
import PluginSettingView
import PluginVideoLibrary
import PluginVideoPlayback
import PluginVideoRepository
import ProviderScene
import ProviderUninstall
import SwiftUI
import WorkbenchRootView

/// ReelPod 的宿主清单：App 与共享装配引擎 LumiFactory 之间的全部差异。
///
/// 主界面使用共享根视图（工具栏 + 内容区），内容区由视频库插件按场景贡献；
/// 视频播放覆盖层通过 `RootViewProviding.addOverlays` 挂到根视图上。
@MainActor
enum ReelPodManifest {
    nonisolated static let mainWindowID = "reelpod.main"
    nonisolated static let settingsWindowID = "reelpod.settings"

    static var manifest: HostManifest {
        HostManifest(
            identity: HostIdentity(
                appName: "ReelPod",
                loggerSubsystem: "com.coffic.reelpod",
                mainWindowID: mainWindowID,
                settingsWindowID: settingsWindowID,
                accessibilityPrefix: "reelpod",
                mainWindowDefaultSize: CGSize(width: 1180, height: 760),
                settingsWindowDefaultSize: CGSize(width: 900, height: 640)
            ),
            makePlugins: { makePlugins() },
            storage: HostStorageConfiguration(
                stateStorePluginID: PluginPluginManager.defaultPluginID
            ),
            theme: HostThemeConfiguration(storageDirectoryName: "ThemeManager"),
            rootViewLayout: .init(showsToolbar: true),
            registerProviders: { kernel in
                try ReelPodHostProviders.register(in: kernel)
            },
            wireKernel: { kernel in
                ReelPodHostProviders.wire(kernel)
            },
            features: HostFeatures(
                showsSettingsToolbarButton: true,
                skipsSharedRootViewWiring: false
            )
        )
    }

    // MARK: - Plugins

    /// ReelPod 只有一套功能：存储 + 设置外壳 + 视频库（仓库 / 播放 / 页面），
    /// 任何一环缺席都无法构成一个可用的应用。因此这里注册的插件全部采用
    /// 不可配置策略（`.required` / `.alwaysOn`），用户不能启停。
    ///
    /// 由此带来的两个结果都是预期的：
    /// - 内核拒绝 `disablePlugin`，历史遗留的「已禁用」持久化状态会被策略覆盖；
    /// - 不存在可配置插件，`PluginPluginManager` 按默认的
    ///   `.onlyWhenConfigurablePluginsExist` 不注册「插件管理」设置入口。
    static func makePlugins() -> [any SuperPlugin] {
        let plugins: [any SuperPlugin] = [
            StoragePluginImpl(),
            PluginSettingView(id: "com.coffic.reelpod.plugin.setting-view"),
            SettingGeneralPlugin(configuration: generalConfiguration),
            PluginVideoRepository.shared,
            PluginVideoPlayback.shared,
            VideoLibraryPlugin.shared,
            PluginPluginManager(),
            AboutPlugin(
                id: "com.coffic.reelpod.plugin.about",
                configuration: AboutConfiguration(
                    officialWebsiteURLString: ReelPodLegalLinks.website.absoluteString,
                    privacyPolicyURLString: ReelPodLegalLinks.privacyPolicy.absoluteString,
                    termsOfServiceURLString: ReelPodLegalLinks.termsOfService.absoluteString
                )
            ),
        ]
        return plugins
    }

    // MARK: - General Settings

    static let generalConfiguration = SettingGeneralConfiguration(
        pluginID: "com.coffic.shared.plugin.setting-general",
        loggerSubsystem: "com.coffic.shared.plugin.setting-general",
        applicationName: "ReelPod",
        description: "Registers the General settings entry with app info and manuals.",
        openSettingsNotificationName: "lumi.openSettings",
        uninstallBranding: UninstallBranding(
            applicationName: "ReelPod",
            willUninstallNotificationName: UninstallBranding.notificationName(forBrandIdentifier: "reelpod"),
            confirmationPhrase: "删除 ReelPod 数据",
            applicationDataDisplayName: "ReelPod 数据",
            applicationDisplayName: "ReelPod 应用",
            whitelistDescriptionName: "ReelPod",
            bundleIdentifierPrefix: "com.coffic.reelpod",
            legacyBundleIdentifier: "com.coffic.reelpod",
            appGroupIdentifiers: [],
            debugAppGroupIdentifiers: [],
            legacyApplicationSupportDirectories: ["com.coffic.reelpod"],
            keychainServices: [],
            debugKeychainServices: []
        ),
        showsUpdateChannelSection: false,
        showsCLIInstallSection: false,
        alwaysShowManualsSection: true,
        showsDiagnosticsSection: false,
        showsUninstallSection: false,
        registersOpenSettingsCommand: false
    )
}

/// ReelPod 的对外法律链接。
enum ReelPodLegalLinks {
    static let website = URL(string: "https://coffic.cn/reelpod")!
    static let privacyPolicy = URL(string: "https://coffic.cn/privacy")!
    static let termsOfService = URL(string: "https://coffic.cn/terms")!
}
