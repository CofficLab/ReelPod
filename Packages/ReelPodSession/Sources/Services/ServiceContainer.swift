import Foundation
import SwiftData

/// Composition root for ReelPod business services (Lumi-style service layer).
@MainActor
public final class ServiceContainer {
    let storage: StorageService
    let library: LibraryService
    let playback: PlaybackService
    let importService: ImportService
    let settings: SettingsService
    let events: ReelPodEventCenter

    public init(modelContext: ModelContext, userDefaults: UserDefaults = .standard) {
        events = .shared
        settings = SettingsService(userDefaults: userDefaults)
        storage = StorageService()
        let videoRepo = VideoRepo(context: modelContext)
        library = LibraryService(videoRepo: videoRepo)
        playback = PlaybackService(context: modelContext)
        importService = ImportService()
    }
}
