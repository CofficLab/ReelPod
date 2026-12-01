import LumiUI
import ReelPodDomain
import KernelCore
import ProviderSettingView
import ReelPodSession
import SwiftUI
import ReelPodSuperLogKit
import os

/// ReelPod-specific settings contributed to the shared settings provider.
@MainActor
public final class SettingsPluginImpl: SuperPlugin, SuperLog {
    public nonisolated static let emoji = "⚙️"
    public nonisolated static let author = "PluginSettings"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.settings")

    public static let shared = SettingsPluginImpl()

    public nonisolated let id = "settings"
    public nonisolated let order = 100
    public nonisolated let displayName = "Settings"

    /// 保留 settings 插件 ID 和必需策略，兼容已保存的插件状态。
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(
            id: id,
            name: displayName,
            description: "ReelPod 专属设置入口。",
            category: .system,
            policy: .required
        )
    }

    public init() {}

    public func onBoot(kernel: KernelCoreContainer) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)正在注册设置插件")
        }

        guard let settings = kernel.resolveProvider((any SettingViewProviding).self) else {
            Self.logger.error("\(Self.t)SettingViewProviding 未注册，跳过 ReelPod 设置入口")
            return
        }

        let items = defaultSettingsEntries
        settings.addEntries(items)
        try kernel.trackContribution {
            settings.removeEntries(ids: Set(items.map(\.id)))
        }

        if Self.verbose {
            Self.logger.info("\(Self.t)设置插件注册完成")
        }
    }

    // MARK: - ReelPod Settings Entries

    private var defaultSettingsEntries: [SettingEntryItem] {
        [
            SettingEntryItem(
                id: "reelpod.repository-status",
                title: String(localized: "Repository Status", bundle: .module),
                systemImage: "externaldrive.fill",
                order: 30
            ) {
                GeneralSettingsView()
            },
            SettingEntryItem(
                id: "reelpod.playback",
                title: String(localized: "Playback", bundle: .module),
                systemImage: "play.circle",
                order: 40
            ) {
                PlaybackSettingsView()
            },
            SettingEntryItem(
                id: "reelpod.library",
                title: String(localized: "Library", bundle: .module),
                systemImage: "books.vertical",
                order: 50
            ) {
                LibrarySettingsView()
            },
        ]
    }
}

// MARK: - Settings Views
//
// 设置标签页全部使用 LumiUI 组件渲染（`AppSettingSection` / `AppSettingRow` /
// `AppSettingToggleRow`），并通过 `@EnvironmentObject` 读取共享的
// `ReelPodViewModel` 会话（由设置窗口注入），改动即时持久化。

/// 标签页通用滚动容器：统一留白与最大宽度，保证各页排版一致。
struct SettingsTabContainer<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                content
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct GeneralSettingsView: View {
    @EnvironmentObject private var session: ReelPodViewModel

    var body: some View {
        SettingsTabContainer {
            AppSettingSection(title: String(localized: "Repository", bundle: .module)) {
                AppSettingRow(
                    title: String(localized: "Status", bundle: .module),
                    icon: "externaldrive.fill"
                ) {
                    Text(session.state.title)
                        .foregroundStyle(.secondary)
                }

                AppSettingRow(
                    title: String(localized: "Location", bundle: .module),
                    icon: "icloud"
                ) {
                    Text(session.repositoryHealth.locationKind.title)
                        .foregroundStyle(.secondary)
                }

                AppSettingRow(
                    title: String(localized: "Folder", bundle: .module),
                    icon: "folder"
                ) {
                    Text(session.repositoryHealth.statusTitle)
                        .foregroundStyle(.secondary)
                }

                AppSettingRow(
                    title: String(localized: "Videos", bundle: .module),
                    icon: "film"
                ) {
                    Text("\(session.videos.count)")
                        .foregroundStyle(.secondary)
                }

                AppSettingRow(
                    title: String(localized: "Path", bundle: .module),
                    icon: "folder.badge.gearshape"
                ) {
                    Text(session.repositoryURL?.path ?? String(localized: "Not available", bundle: .module))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }

                HStack(spacing: 10) {
                    Button {
                        session.refresh()
                    } label: {
                        Label(String(localized: "Rescan", bundle: .module), systemImage: "arrow.clockwise")
                    }

                    if session.repositoryURL != nil {
                        Button {
                            session.openRepository()
                        } label: {
                            Label(String(localized: "Open Folder", bundle: .module), systemImage: "folder")
                        }
                    }
                }
                .padding(.top, 6)

                if !session.repositoryHealth.message.isEmpty {
                    Text(session.repositoryHealth.message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct PlaybackSettingsView: View {
    @EnvironmentObject private var session: ReelPodViewModel
    @State private var isConfirmingHistoryClear = false

    var body: some View {
        SettingsTabContainer {
            AppSettingSection(title: String(localized: "Playback", bundle: .module)) {
                AppSettingRow(
                    title: String(localized: "Playback Speed", bundle: .module),
                    icon: "gauge.with.dots.needle.50percent"
                ) {
                    Picker(String(localized: "Playback Speed", bundle: .module), selection: $session.playbackRate) {
                        ForEach(PlaybackRate.allCases) { rate in
                            Text(rate.title).tag(rate)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                AppSettingRow(
                    title: String(localized: "Skip Interval", bundle: .module),
                    icon: "forward.end.alt"
                ) {
                    Picker(String(localized: "Skip Interval", bundle: .module), selection: $session.playbackSkipInterval) {
                        ForEach(PlaybackSkipInterval.allCases) { interval in
                            Text(interval.title).tag(interval)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                AppSettingToggleRow(
                    String(localized: "Auto-Play Next Video", bundle: .module),
                    icon: "play.fill",
                    isOn: $session.isAutoPlayNextEnabled
                )

                AppSettingToggleRow(
                    String(localized: "Restore Last Playback on Launch", bundle: .module),
                    description: String(localized: "Resume the last played video when the app starts.", bundle: .module),
                    icon: "clock.arrow.circlepath",
                    isOn: $session.restoresLastPlaybackOnLaunch
                )

                AppSettingRow(
                    title: String(localized: "Clear Playback History", bundle: .module),
                    icon: "trash",
                    action: { isConfirmingHistoryClear = true }
                ) {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .confirmationDialog(
            String(localized: "Confirm Clear Playback History", bundle: .module),
            isPresented: $isConfirmingHistoryClear,
            titleVisibility: .visible
        ) {
            Button(String(localized: "Clear History", bundle: .module), role: .destructive) {
                session.clearPlaybackHistory()
            }

            Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
        } message: {
            Text("Saved positions, watched state, play counts, and last played dates will be removed.", bundle: .module)
        }
    }
}

struct LibrarySettingsView: View {
    @EnvironmentObject private var session: ReelPodViewModel
    @State private var isConfirmingIndexRebuild = false
    @State private var isConfirmingThumbnailClear = false

    var body: some View {
        SettingsTabContainer {
            AppSettingSection(title: String(localized: "Library", bundle: .module)) {
                AppSettingRow(
                    title: String(localized: "Default View", bundle: .module),
                    icon: "rectangle.grid.1x2"
                ) {
                    Picker(String(localized: "Default View", bundle: .module), selection: $session.viewMode) {
                        ForEach(VideoLibraryViewMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.systemImage).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                AppSettingRow(
                    title: String(localized: "Default Sort", bundle: .module),
                    icon: "arrow.up.arrow.down"
                ) {
                    Picker(String(localized: "Default Sort", bundle: .module), selection: $session.sortOrder) {
                        ForEach(VideoSortOrder.allCases) { order in
                            Text(order.title).tag(order)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                AppSettingToggleRow(
                    String(localized: "Allow Cellular Downloads", bundle: .module),
                    description: String(localized: "When off, ReelPod blocks iCloud video downloads on cellular or hotspot networks to avoid unexpected large data use.", bundle: .module),
                    icon: "antenna.radiowaves.left.and.right",
                    isOn: $session.allowsCellularDownloads
                )

                AppSettingRow(
                    title: String(localized: "Rebuild Index", bundle: .module),
                    icon: "arrow.triangle.2.circlepath",
                    action: { isConfirmingIndexRebuild = true }
                ) {
                    if session.isRebuildingIndex {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .disabled(session.isRebuildingIndex)
            }

            AppSettingSection(title: String(localized: "Cache", bundle: .module)) {
                AppSettingRow(
                    title: String(localized: "Clear Thumbnail Cache", bundle: .module),
                    icon: "photo.on.rectangle.angled",
                    action: { isConfirmingThumbnailClear = true }
                ) {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .confirmationDialog(
            String(localized: "Rebuild library index?", bundle: .module),
            isPresented: $isConfirmingIndexRebuild,
            titleVisibility: .visible
        ) {
            Button(String(localized: "Rebuild Index", bundle: .module)) {
                session.rebuildLibraryIndex()
            }

            Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
        } message: {
            Text("This will clear the thumbnail cache and rescan the repository.", bundle: .module)
        }
        .confirmationDialog(
            String(localized: "Confirm Clear Thumbnail Cache", bundle: .module),
            isPresented: $isConfirmingThumbnailClear,
            titleVisibility: .visible
        ) {
            Button(String(localized: "Clear Cache", bundle: .module), role: .destructive) {
                session.clearThumbnailCache()
            }

            Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
        } message: {
            Text("Thumbnails will be generated again as videos appear in the library.", bundle: .module)
        }
    }
}
