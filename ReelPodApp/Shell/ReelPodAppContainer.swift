import ReelPodCoreKit
import ReelPodDomain
import KernelCore
import ProviderReelPod
import ReelPodSession
import SwiftData
import SwiftUI

/// Composition root for the ReelPod app shell.
@MainActor
public final class ReelPodAppContainer: ObservableObject {
    private let providers: ProviderManager

    public let kernel: KernelCoreContainer?
    public var app: AppServiceContainer { providers.app }
    public var services: ServiceContainer { providers.services }
    public var session: ReelPodViewModel { providers.session }
    public var pluginService: PluginService { providers.app.plugin }
    public var modelContainer: ModelContainer { providers.modelContainer }
    public let sheetPresenter = ReelPodSheetPresenter()

    /// Reflects the currently playing video name for view observation.
    @Published public var playbackTitle: String = ""

    public init(modelContainer: ModelContainer, kernel: KernelCoreContainer? = nil) {
        self.providers = ProviderManager(modelContainer: modelContainer)
        self.kernel = kernel
        startPlaybackTitleSync()
    }

    private var playbackTimer: Timer?

    private func startPlaybackTitleSync() {
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let newTitle = self.kernel?.playback?.currentItemURL?.lastPathComponent ?? ""
                if newTitle != self.playbackTitle {
                    self.playbackTitle = newTitle
                }
            }
        }
    }

    public func pluginContext(
        activeSectionID: String = "main",
        activeSectionTitle: String = "ReelPod",
        importActions: ReelPodImportActions? = nil
    ) -> ReelPodPluginContext {
        let playbackActions = ReelPodPlaybackActions(
            play: { [session] url in session.play(url: url) },
            playQueue: { [session] urls, title, index in session.playQueue(urls: urls, title: title, startingAt: index) },
            stop: { [session] in session.stopPlayback() }
        )
        let repositoryState = ReelPodRepositoryState(repositoryURL: session.repositoryURL)

        return ReelPodPluginContext(
            activeSectionID: activeSectionID,
            activeSectionTitle: activeSectionTitle,
            dependencies: ReelPodPluginDependencies { dependencies in
                dependencies.register(AppServiceContainer.self, app)
                dependencies.register(ServiceContainer.self, services)
                dependencies.register(ReelPodViewModel.self, session)
                dependencies.register(ReelPodSheetPresenter.self, sheetPresenter)
                dependencies.register(ReelPodPlaybackActions.self, playbackActions)
                dependencies.register(ReelPodRepositoryState.self, repositoryState)
                if let importActions {
                    dependencies.register(ReelPodImportActions.self, importActions)
                }
            }
        )
    }
}
