import KernelCore
import LumiFactory
import PluginAbout
import PluginPluginManager
import PluginReelPodStorage
import PluginRepository
import PluginSettingGeneral
import PluginSettings
import ProviderUninstall
import ReelPodCoreKit
import SwiftUI

#if os(macOS)
import PluginCommand
import PluginHEVCDecoder
import PluginOpenCurrentFileLocation
import PluginPlayback
import PluginRepositoryBrowser
import PluginSettingView
import PluginSettingsToolbar
import PluginThemePack
#else
import AVFAudio
import OSLog
import PluginiOSPlayback
import PluginVideoLibrary
import ProviderSettingView
#endif

/// ReelPod 的宿主清单：App 与共享装配引擎 LumiFactory 之间的全部差异。
///
/// ReelPod 保留自有窗口壳（macOS `.automatic` 标题栏 + SwiftData/CloudKit 容器
/// 生命周期 + 设置页会话注入；iOS 三标签 TabView），装配流水线、插件迁移、
/// 存储/主题兼容与命令菜单仍由 LumiFactory 解释执行。
/// 插件 id、存储目录与窗口 id 沿用迁移前取值，延续既有用户数据。
@MainActor
enum ReelPodManifest {
    nonisolated static let mainWindowID = "reelpod.main"
    nonisolated static let settingsWindowID = "reelpod.settings"

    static var manifest: HostManifest {
        let identity = HostIdentity(
            appName: "ReelPod",
            loggerSubsystem: "com.coffic.reelpod",
            mainWindowID: mainWindowID,
            settingsWindowID: settingsWindowID,
            accessibilityPrefix: "reelpod",
            mainWindowDefaultSize: CGSize(width: 1180, height: 760),
            settingsWindowDefaultSize: CGSize(width: 960, height: 520)
        )
        var manifest = HostManifest(
            identity: identity,
            makePlugins: { makePlugins() },
            storage: HostStorageConfiguration(
                stateStorePluginID: PluginPluginManager.defaultPluginID
            ),
            // 迁移前 macOS/iOS 都用 DefaultThemeProviding() 默认目录
            // AppSupport/<bundleID>/ThemeManager，与基线默认一致，无需重定向。
            // 主题包目录不在装配期预注册（沿用 ThemePackPlugin() 全量注册）。
            theme: HostThemeConfiguration(storageDirectoryName: "ThemeManager"),
            features: HostFeatures(
                // 设置齿轮由 SettingsToolbarPluginImpl 贡献（AX: reelpod.settings），
                // 宿主不再重复接线；根视图 regions 由 AppLayoutView 自行渲染。
                showsSettingsToolbarButton: false,
                skipsSharedRootViewWiring: true
            )
        )
        #if !os(macOS)
        // iOS 设置标签页直接渲染 DefaultSettingViewProviding 的条目列表；
        // macOS 的 SettingViewProviding 由装配基线注册。
        manifest.registerProviders = { kernel in
            try kernel.registerProvider(
                (any SettingViewProviding).self,
                DefaultSettingViewProviding()
            )
        }
        // 迁移前 iOS 在内核装配前配置音频会话；装配收尾钩子等价承接。
        manifest.wireKernel = { _ in configureAudioSession() }
        #endif
        return manifest
    }

    // MARK: - Plugins

    static func makePlugins() -> [any SuperPlugin] {
        var plugins: [any SuperPlugin] = [StoragePluginImpl()]
        #if os(macOS)
        // 命令菜单体系（主题菜单）：CommandPlugin(order=0) 最先注册 CommandProviding。
        plugins.append(CommandPlugin())
        plugins.append(PluginSettingView(id: "com.coffic.lumi.plugin.setting-view"))
        #endif
        plugins.append(SettingGeneralPlugin(configuration: generalConfiguration))
        plugins.append(SettingsPluginImpl())
        plugins.append(RepositoryPlugin())
        #if os(macOS)
        plugins += [
            HEVCDecoderPluginImpl(),
            PlaybackPluginImpl(),
            RepositoryBrowserPluginImpl(),
            OpenCurrentFileLocationPluginImpl(),
            SettingsToolbarPluginImpl(),
            ThemePackPlugin(),
            AboutPlugin(
                id: "com.coffic.reelpod.plugin.about",
                configuration: AboutConfiguration(
                    officialWebsiteURLString: ReelPodLegalLinks.website.absoluteString,
                    privacyPolicyURLString: ReelPodLegalLinks.privacyPolicy.absoluteString,
                    termsOfServiceURLString: ReelPodLegalLinks.termsOfService.absoluteString
                )
            ),
        ]
        plugins.append(PluginPluginManager())
        #else
        plugins += [
            iOSPlaybackPluginImpl(),
            VideoLibraryPluginImpl(),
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
        #endif
        return plugins
    }

    // MARK: - General Settings

    /// 迁移前页面只有应用信息 + 说明书，没有更新通道 / CLI / 诊断 / 卸载区块。
    /// ⌘, 由 HostCommands 提供，插件不再重复注册。
    static let generalConfiguration = SettingGeneralConfiguration(
        pluginID: "com.coffic.shared.plugin.setting-general",
        loggerSubsystem: "com.coffic.shared.plugin.setting-general",
        applicationName: "ReelPod",
        description: "Registers the General settings entry with app info and manuals.",
        openSettingsNotificationName: "lumi.openSettings",
        uninstallBranding: uninstallBranding,
        showsUpdateChannelSection: false,
        showsCLIInstallSection: false,
        alwaysShowManualsSection: true,
        showsDiagnosticsSection: false,
        showsUninstallSection: false,
        registersOpenSettingsCommand: false
    )

    static let uninstallBranding = UninstallBranding(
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
    )

    // MARK: - Audio Session

    #if os(iOS)
    private static func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true, options: [])
        } catch {
            Logger(subsystem: "com.coffic.reelpod", category: "factory.ios")
                .error("Audio session setup failed: \(error.localizedDescription)")
        }
    }
    #endif
}