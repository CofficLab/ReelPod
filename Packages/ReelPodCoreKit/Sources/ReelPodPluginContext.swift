import Foundation

public struct ReelPodPluginDependencies {
    private var values: [ObjectIdentifier: Any]

    public init() {
        self.values = [:]
    }

    public init(_ configure: (inout ReelPodPluginDependencies) -> Void) {
        self.init()
        configure(&self)
    }

    public mutating func register<T>(_ type: T.Type, _ value: T) {
        values[ObjectIdentifier(type)] = value
    }

    public func resolve<T>(_ type: T.Type = T.self) -> T? {
        values[ObjectIdentifier(type)] as? T
    }
}

public struct ReelPodPluginContext {
    public let activeSectionID: String
    public let activeSectionTitle: String
    public let dependencies: ReelPodPluginDependencies

    public init(
        activeSectionID: String,
        activeSectionTitle: String,
        dependencies: ReelPodPluginDependencies = ReelPodPluginDependencies()
    ) {
        self.activeSectionID = activeSectionID
        self.activeSectionTitle = activeSectionTitle
        self.dependencies = dependencies
    }

    public func resolve<T>(_ type: T.Type = T.self) -> T? {
        dependencies.resolve(type)
    }
}
