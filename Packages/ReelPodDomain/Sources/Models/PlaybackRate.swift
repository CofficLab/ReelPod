import Foundation

public enum PlaybackRate: String, CaseIterable, Identifiable, Sendable {
    case half = "0.5"
    case threeQuarters = "0.75"
    case normal = "1.0"
    case oneAndQuarter = "1.25"
    case oneAndHalf = "1.5"
    case double = "2.0"

    public var id: String { rawValue }

    public var value: Float {
        switch self {
        case .half:
            0.5
        case .threeQuarters:
            0.75
        case .normal:
            1
        case .oneAndQuarter:
            1.25
        case .oneAndHalf:
            1.5
        case .double:
            2
        }
    }

    public var title: String {
        switch self {
        case .half:
            "0.5x"
        case .threeQuarters:
            "0.75x"
        case .normal:
            "1x"
        case .oneAndQuarter:
            "1.25x"
        case .oneAndHalf:
            "1.5x"
        case .double:
            "2x"
        }
    }
}
