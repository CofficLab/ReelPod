import ReelPodSession
import SwiftData
import SwiftUI

/// Wires app-shell services, session services and coordination (Lumi ProviderManager pattern).
@MainActor
final class ProviderManager: ObservableObject {
    /// Core app-layer services (plugin discovery, shell coordination).
    let app: AppServiceContainer
    /// Session/business services (library, storage, playback).
    let services: ServiceContainer
    let session: ReelPodViewModel
    let modelContainer: ModelContainer

    init(
        app: AppServiceContainer = AppServiceContainer(),
        modelContainer: ModelContainer
    ) {
        self.app = app
        self.modelContainer = modelContainer
        let context = modelContainer.mainContext
        self.services = ServiceContainer(modelContext: context)
        self.session = ReelPodViewModel(services: services)
    }
}
