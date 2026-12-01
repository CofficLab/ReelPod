import Foundation

/// Controls whether a plugin participates in registration and whether
/// the user can toggle it at runtime.
public enum PluginPolicy: String, Sendable, Codable {
    case alwaysOn
    case optOut
    case optIn
    case disabled

    public var shouldRegister: Bool {
        self != .disabled
    }

    public var allowUserToggle: Bool {
        switch self {
        case .alwaysOn, .disabled: false
        case .optOut, .optIn: true
        }
    }

    public var defaultEnabled: Bool {
        switch self {
        case .alwaysOn, .optOut: true
        case .optIn, .disabled: false
        }
    }
}
