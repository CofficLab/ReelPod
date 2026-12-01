#if os(macOS)
import AppKit
import KernelCore
import ProviderReelPod
import SwiftUI

@MainActor
public final class OpenCurrentFileLocationPluginImpl: SuperPlugin, ToolbarContributing {
    public nonisolated let id = "open-current-file-location"
    public nonisolated let order = 900
    public nonisolated let displayName = "Open Current File Location"
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(id: id, name: displayName, category: .integration)
    }

    public init() {}

    public func toolbarContributions(context: ToolbarContributionContext) -> [ToolbarContribution] {
        [
            ToolbarContribution(id: "\(id).toolbar") {
                OpenCurrentFileLocationButton(kernel: context.kernel)
            }
        ]
    }
}

private struct OpenCurrentFileLocationButton: View {
    let kernel: KernelCoreContainer

    private var currentURL: URL? {
        kernel.playback?.currentItemURL
    }

    var body: some View {
        Button {
            openCurrentFileLocation()
        } label: {
            Image(systemName: "folder")
        }
        .help("Open Current File Location")
        .disabled(currentURL == nil)
    }

    private func openCurrentFileLocation() {
        guard let url = currentURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
#endif
