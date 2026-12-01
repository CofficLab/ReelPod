import ReelPodDomain
import ReelPodSession
import SwiftUI

public struct SettingsView: View {
    let repositoryURL: URL?
    let repositoryHealth: RepositoryHealth
    let state: RepositoryState
    let videoCount: Int
    let refresh: () -> Void
    let openRepository: () -> Void
    let createFolder: (String) -> Void
    let rebuildLibraryIndex: () -> Void
    let clearPlaybackHistory: () -> Void
    let clearThumbnailCache: () -> Void
    let isRebuildingIndex: Bool
    @Binding var sortOrder: VideoSortOrder
    @Binding var viewMode: VideoLibraryViewMode
    @Binding var autoPlayNext: Bool
    @Binding var restoreLastPlayback: Bool
    @Binding var allowCellularDownloads: Bool
    @Binding var playbackRate: PlaybackRate
    @Binding var playbackSkipInterval: PlaybackSkipInterval
    var pluginSettingViews: [AnyView] = []

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingHistoryClear = false
    @State private var isConfirmingThumbnailClear = false
    @State private var isConfirmingIndexRebuild = false
    @State private var isShowingDebugInfo = false
    @State private var isShowingNewFolder = false
    @State private var folderName = ""

    public var body: some View {
        NavigationStack {
            Form {
                Section(String(localized: "Repository", bundle: .module)) {
                    LabeledContent(String(localized: "Status", bundle: .module), value: state.title)
                    LabeledContent(String(localized: "iCloud", bundle: .module), value: repositoryHealth.locationKind.title)
                    LabeledContent(String(localized: "Folder", bundle: .module), value: repositoryHealth.statusTitle)
                    LabeledContent(String(localized: "Issue", bundle: .module), value: repositoryHealth.issue.title)
                    LabeledContent(String(localized: "Readable", bundle: .module), value: repositoryHealth.isReadable ? String(localized: "Yes", bundle: .module) : String(localized: "No", bundle: .module))
                    LabeledContent(String(localized: "Writable", bundle: .module), value: repositoryHealth.isWritable ? String(localized: "Yes", bundle: .module) : String(localized: "No", bundle: .module))
                    LabeledContent(String(localized: "Videos", bundle: .module), value: "\(videoCount)")
                    Text(repositoryHealth.message)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let repositoryURL {
                        LabeledContent(String(localized: "Path", bundle: .module)) {
                            Text(repositoryURL.path)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .multilineTextAlignment(.trailing)
                                .lineLimit(3)
                                .truncationMode(.middle)
                        }
                    } else {
                        LabeledContent(String(localized: "Path", bundle: .module), value: "Not available")
                    }

                    HStack {
                        Button(String(localized: "Rescan", bundle: .module), systemImage: "arrow.clockwise", action: refresh)

                        if repositoryURL != nil {
                            Button(String(localized: "Open Folder", bundle: .module), systemImage: "folder", action: openRepository)
                        }

                        Button(String(localized: "New Folder", bundle: .module), systemImage: "folder.badge.plus") {
                            folderName = ""
                            isShowingNewFolder = true
                        }
                        .disabled(!repositoryHealth.isWritable)
                    }
                }

                Section(String(localized: "Library", bundle: .module)) {
                    Button {
                        isConfirmingIndexRebuild = true
                    } label: {
                        Label(
                            isRebuildingIndex ? String(localized: "Rebuilding Index...", bundle: .module) : String(localized: "Rebuild Index", bundle: .module),
                            systemImage: "arrow.triangle.2.circlepath"
                        )
                    }
                    .disabled(isRebuildingIndex)

                    Picker(String(localized: "Default View", bundle: .module), selection: $viewMode) {
                        ForEach(VideoLibraryViewMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.systemImage).tag(mode)
                        }
                    }

                    Picker(String(localized: "Default Sort", bundle: .module), selection: $sortOrder) {
                        ForEach(VideoSortOrder.allCases) { order in
                            Text(order.title).tag(order)
                        }
                    }
                }

                Section(String(localized: "Playback", bundle: .module)) {
                    Picker(String(localized: "Playback Speed", bundle: .module), selection: $playbackRate) {
                        ForEach(PlaybackRate.allCases) { rate in
                            Text(rate.title).tag(rate)
                        }
                    }

                    Picker(String(localized: "Skip Interval", bundle: .module), selection: $playbackSkipInterval) {
                        ForEach(PlaybackSkipInterval.allCases) { interval in
                            Text(interval.title).tag(interval)
                        }
                    }

                    Toggle(String(localized: "Auto-Play Next Video", bundle: .module), isOn: $autoPlayNext)
                    Toggle(String(localized: "Restore Last Playback on Launch", bundle: .module), isOn: $restoreLastPlayback)

                    Button(String(localized: "Clear Playback History", bundle: .module), systemImage: "trash", role: .destructive) {
                        isConfirmingHistoryClear = true
                    }
                }

                #if os(iOS)
                Section(String(localized: "Downloads", bundle: .module)) {
                    Toggle(String(localized: "Allow Cellular Downloads", bundle: .module), isOn: $allowCellularDownloads)

                    Text("When off, ReelPod blocks iCloud video downloads on cellular or hotspot networks to avoid unexpected large data use.", bundle: .module)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                #endif

                Section(String(localized: "Cache", bundle: .module)) {
                    Button(String(localized: "Clear Thumbnail Cache", bundle: .module), systemImage: "photo.on.rectangle.angled", role: .destructive) {
                        isConfirmingThumbnailClear = true
                    }
                }

                // Plugin-contributed settings sections
                ForEach(0..<pluginSettingViews.count, id: \.self) { index in
                    pluginSettingViews[index]
                }

                #if DEBUG
                Section(String(localized: "Debug", bundle: .module)) {
                    Button(String(localized: "Debug Info", bundle: .module), systemImage: "ladybug") {
                        isShowingDebugInfo = true
                    }
                }
                #endif
            }
            .formStyle(.grouped)
            .navigationTitle(String(localized: "Settings", bundle: .module))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Done", bundle: .module)) {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                String(localized: "Confirm Clear Playback History", bundle: .module),
                isPresented: $isConfirmingHistoryClear,
                titleVisibility: .visible
            ) {
                Button(String(localized: "Clear History", bundle: .module), role: .destructive) {
                    clearPlaybackHistory()
                }

                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("Saved positions, watched state, play counts, and last played dates will be removed.", bundle: .module)
            }
            .confirmationDialog(
                String(localized: "Confirm Clear Thumbnail Cache", bundle: .module),
                isPresented: $isConfirmingThumbnailClear,
                titleVisibility: .visible
            ) {
                Button(String(localized: "Clear Cache", bundle: .module), role: .destructive) {
                    clearThumbnailCache()
                }

                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("Thumbnails will be generated again as videos appear in the library.", bundle: .module)
            }
            .confirmationDialog(
                String(localized: "Rebuild library index?", bundle: .module),
                isPresented: $isConfirmingIndexRebuild,
                titleVisibility: .visible
            ) {
                Button(String(localized: "Rebuild Index", bundle: .module)) {
                    rebuildLibraryIndex()
                }

                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("This will clear the thumbnail cache and rescan the repository.", bundle: .module)
            }
            .alert(String(localized: "New Folder", bundle: .module), isPresented: $isShowingNewFolder) {
                TextField(String(localized: "Name", bundle: .module), text: $folderName)

                Button(String(localized: "Create", bundle: .module)) {
                    createFolder(folderName)
                }

                Button(String(localized: "Cancel", bundle: .module), role: .cancel) {}
            } message: {
                Text("The folder will be created in the ReelPod repository root.", bundle: .module)
            }
            #if DEBUG
            .sheet(isPresented: $isShowingDebugInfo) {
                DebugInfoView(
                    repositoryURL: repositoryURL,
                    repositoryHealth: repositoryHealth,
                    state: state,
                    videoCount: videoCount,
                    sortOrder: sortOrder,
                    viewMode: viewMode,
                    autoPlayNext: autoPlayNext,
                    restoreLastPlayback: restoreLastPlayback,
                    allowCellularDownloads: allowCellularDownloads,
                    playbackRate: playbackRate,
                    playbackSkipInterval: playbackSkipInterval
                )
            }
            #endif
        }
        .frame(minWidth: 420, minHeight: 320)
    }
}

#if DEBUG
private struct DebugInfoView: View {
    let repositoryURL: URL?
    let repositoryHealth: RepositoryHealth
    let state: RepositoryState
    let videoCount: Int
    let sortOrder: VideoSortOrder
    let viewMode: VideoLibraryViewMode
    let autoPlayNext: Bool
    let restoreLastPlayback: Bool
    let allowCellularDownloads: Bool
    let playbackRate: PlaybackRate
    let playbackSkipInterval: PlaybackSkipInterval

    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationStack {
            Form {
                Section(String(localized: "App", bundle: .module)) {
                    LabeledContent(String(localized: "Bundle ID", bundle: .module), value: bundleIdentifier)
                    LabeledContent(String(localized: "Version", bundle: .module), value: appVersion)
                    LabeledContent(String(localized: "Build", bundle: .module), value: buildNumber)
                    LabeledContent(String(localized: "Platform", bundle: .module), value: platformName)
                    LabeledContent(String(localized: "OS", bundle: .module), value: ProcessInfo.processInfo.operatingSystemVersionString)
                }

                Section(String(localized: "Repository", bundle: .module)) {
                    LabeledContent(String(localized: "State", bundle: .module), value: state.title)
                    LabeledContent(String(localized: "Detail", bundle: .module), value: state.detail)
                    LabeledContent(String(localized: "Location", bundle: .module), value: repositoryHealth.locationKind.title)
                    LabeledContent(String(localized: "Status", bundle: .module), value: repositoryHealth.statusTitle)
                    LabeledContent(String(localized: "Issue", bundle: .module), value: repositoryHealth.issue.title)
                    LabeledContent(String(localized: "Readable", bundle: .module), value: repositoryHealth.isReadable ? String(localized: "Yes", bundle: .module) : String(localized: "No", bundle: .module))
                    LabeledContent(String(localized: "Writable", bundle: .module), value: repositoryHealth.isWritable ? String(localized: "Yes", bundle: .module) : String(localized: "No", bundle: .module))
                    LabeledContent(String(localized: "Directory", bundle: .module), value: repositoryHealth.isDirectory ? String(localized: "Yes", bundle: .module) : String(localized: "No", bundle: .module))
                    LabeledContent(String(localized: "Videos", bundle: .module), value: "\(videoCount)")

                    if let repositoryURL {
                        LabeledContent(String(localized: "Path", bundle: .module)) {
                            Text(repositoryURL.path)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .multilineTextAlignment(.trailing)
                                .lineLimit(3)
                                .truncationMode(.middle)
                        }
                    }

                    Text(repositoryHealth.message)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section(String(localized: "Preferences", bundle: .module)) {
                    LabeledContent(String(localized: "Sort", bundle: .module), value: sortOrder.title)
                    LabeledContent(String(localized: "View", bundle: .module), value: viewMode.title)
                    LabeledContent(String(localized: "Auto-Play Next", bundle: .module), value: autoPlayNext ? String(localized: "On", bundle: .module) : String(localized: "Off", bundle: .module))
                    LabeledContent(String(localized: "Restore Last Playback", bundle: .module), value: restoreLastPlayback ? String(localized: "On", bundle: .module) : String(localized: "Off", bundle: .module))
                    LabeledContent(String(localized: "Cellular Downloads", bundle: .module), value: allowCellularDownloads ? String(localized: "Allowed", bundle: .module) : String(localized: "Blocked", bundle: .module))
                    LabeledContent(String(localized: "Playback Speed", bundle: .module), value: playbackRate.title)
                    LabeledContent(String(localized: "Skip Interval", bundle: .module), value: playbackSkipInterval.title)
                }

                Section(String(localized: "Raw", bundle: .module)) {
                    Text(debugSummary)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(String(localized: "Debug Info", bundle: .module))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Done", bundle: .module)) {
                        dismiss()
                    }
                }
            }
        }
        .frame(minWidth: 480, minHeight: 520)
    }

    private var debugSummary: String {
        [
            "Bundle ID: \(bundleIdentifier)",
            "Version: \(appVersion)",
            "Build: \(buildNumber)",
            "Platform: \(platformName)",
            "OS: \(ProcessInfo.processInfo.operatingSystemVersionString)",
            "State: \(state.title)",
            "State Detail: \(state.detail)",
            "Repository Location: \(repositoryHealth.locationKind.title)",
            "Repository Status: \(repositoryHealth.statusTitle)",
            "Readable: \(repositoryHealth.isReadable)",
            "Writable: \(repositoryHealth.isWritable)",
            "Directory: \(repositoryHealth.isDirectory)",
            "Videos: \(videoCount)",
            "Path: \(repositoryURL?.path ?? String(localized: "Not available", bundle: .module))",
            "Sort: \(sortOrder.title)",
            "View: \(viewMode.title)",
            "Playback Speed: \(playbackRate.title)",
            "Skip Interval: \(playbackSkipInterval.title)",
            "Auto-Play Next: \(autoPlayNext)",
            "Restore Last Playback: \(restoreLastPlayback)",
            "Cellular Downloads: \(allowCellularDownloads)"
        ].joined(separator: "\n")
    }

    private var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? String(localized: "Unknown", bundle: .module)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? String(localized: "Unknown", bundle: .module)
    }

    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? String(localized: "Unknown", bundle: .module)
    }

    private var platformName: String {
        #if os(macOS)
        "macOS"
        #elseif os(iOS)
        "iOS/iPadOS"
        #else
        "Unknown"
        #endif
    }
}
#endif

#if ENABLE_SWIFTUI_PREVIEWS
#Preview {
    SettingsView(
        repositoryURL: URL(filePath: "/Users/example/Library/Mobile Documents/com~apple~CloudDocs/ReelPod"),
        repositoryHealth: RepositoryHealth(
            locationKind: .iCloudDriveFallback,
            issue: .none,
            isReadable: true,
            isWritable: true,
            isDirectory: true,
            message: "Using the iCloud Drive folder fallback."
        ),
        state: .ready(URL(filePath: "/Users/example/Library/Mobile Documents/com~apple~CloudDocs/ReelPod"), 12),
        videoCount: 12,
        refresh: {},
        openRepository: {},
        createFolder: { _ in },
        rebuildLibraryIndex: {},
        clearPlaybackHistory: {},
        clearThumbnailCache: {},
        isRebuildingIndex: false,
        sortOrder: .constant(.title),
        viewMode: .constant(.list),
        autoPlayNext: .constant(false),
        restoreLastPlayback: .constant(true),
        allowCellularDownloads: .constant(false),
        playbackRate: .constant(.normal),
        playbackSkipInterval: .constant(.fifteen)
    )
}
#endif
