import Foundation

public enum PlaybackSystemIntegrationFeature: String, CaseIterable, Sendable {
    case airPlay
    case systemVolume
    case systemMediaControls
}

public enum PlaybackSystemIntegrationStatus: Equatable, Sendable {
    case useSystemPlayerControls
    case requiresDeviceValidation
    case deferredAfterOneZero
}

public struct PlaybackSystemIntegrationDecision: Equatable, Sendable {
    public let feature: PlaybackSystemIntegrationFeature
    public let status: PlaybackSystemIntegrationStatus
    public let title: String
    public let detail: String
    public let isOneZeroRequirement: Bool
}

public enum PlaybackSystemIntegrationPolicy {
    public static func decision(for feature: PlaybackSystemIntegrationFeature) -> PlaybackSystemIntegrationDecision {
        switch feature {
        case .airPlay:
            return PlaybackSystemIntegrationDecision(
                feature: feature,
                status: .requiresDeviceValidation,
                title: String(localized: "AirPlay", bundle: .module),
                detail: """
                ReelPod exposes the system AirPlay route picker beside the player and keeps AVKit as the playback \
                surface. Receiver discovery and routed playback still require real-device validation.
                """,
                isOneZeroRequirement: false
            )
        case .systemVolume:
            return PlaybackSystemIntegrationDecision(
                feature: feature,
                status: .useSystemPlayerControls,
                title: String(localized: "System Volume", bundle: .module),
                detail: """
                ReelPod does not add an in-app volume slider for 1.0. Volume remains owned by hardware keys, \
                Control Center, menu bar controls, and AVKit's platform playback UI.
                """,
                isOneZeroRequirement: true
            )
        case .systemMediaControls:
            return PlaybackSystemIntegrationDecision(
                feature: feature,
                status: .deferredAfterOneZero,
                title: String(localized: "System Media Controls", bundle: .module),
                detail: """
                Lock screen, Control Center, and remote command center integration require a broader Now Playing \
                session design. ReelPod 1.0 keeps in-app playback commands and persists progress on lifecycle changes.
                """,
                isOneZeroRequirement: false
            )
        }
    }

    public static var oneZeroDecisions: [PlaybackSystemIntegrationDecision] {
        PlaybackSystemIntegrationFeature.allCases.map(decision)
    }
}
