import Foundation

public enum PlaybackSkipInterval: Int, CaseIterable, Identifiable, Sendable {
    case five = 5
    case ten = 10
    case fifteen = 15
    case thirty = 30
    case sixty = 60

    public var id: Int { rawValue }
    public var seconds: TimeInterval { TimeInterval(rawValue) }
    public var title: String { String(localized: "\(rawValue) seconds", bundle: .module) }
}
