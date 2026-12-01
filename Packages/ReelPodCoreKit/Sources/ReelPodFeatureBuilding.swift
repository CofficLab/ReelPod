import Foundation

/// Actions the import plugin can trigger from the app shell.
@MainActor
public struct ReelPodImportActions {
    public let presentImporter: () -> Void
    public let importURLs: @MainActor ([URL]) async -> Void
    public let isImporting: () -> Bool

    public init(
        presentImporter: @escaping () -> Void,
        importURLs: @escaping @MainActor ([URL]) async -> Void,
        isImporting: @escaping () -> Bool
    ) {
        self.presentImporter = presentImporter
        self.importURLs = importURLs
        self.isImporting = isImporting
    }
}

/// Actions plugins use to request playback without depending on session types.
@MainActor
public struct ReelPodPlaybackActions {
    public let play: (URL) -> Void
    public let playQueue: (_ urls: [URL], _ title: String?, _ startIndex: Int) -> Void
    public let stop: () -> Void

    public init(
        play: @escaping (URL) -> Void,
        playQueue: @escaping (_ urls: [URL], _ title: String?, _ startIndex: Int) -> Void,
        stop: @escaping () -> Void
    ) {
        self.play = play
        self.playQueue = playQueue
        self.stop = stop
    }
}

/// Lightweight repository snapshot for plugins that only need the active folder URL.
public struct ReelPodRepositoryState {
    public let repositoryURL: URL?

    public init(repositoryURL: URL?) {
        self.repositoryURL = repositoryURL
    }
}
