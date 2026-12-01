import ReelPodCoreKit
import ReelPodSession
import SwiftUI

/// App-level service container (plugin service).
@MainActor
public final class AppServiceContainer: ObservableObject {
    public let plugin = PluginService()

    public init() {}
}
