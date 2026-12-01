import Foundation

/// Static metadata that describes a plugin.
///
/// Each plugin **must** provide a `metadata` value via a `static let`
/// property.  The registry reads this information at launch time to
/// decide whether (and in what order) to activate the plugin.
public struct PluginMetadata: Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let description: String
    public let iconName: String
    public let order: Int
    public let policy: PluginPolicy

    public var shouldRegister: Bool {
        policy.shouldRegister
    }

    public init(
        id: String,
        displayName: String,
        description: String,
        iconName: String = "puzzlepiece.extension",
        order: Int = 9999,
        policy: PluginPolicy = .alwaysOn
    ) {
        self.id = id
        self.displayName = displayName
        self.description = description
        self.iconName = iconName
        self.order = order
        self.policy = policy
    }
}
