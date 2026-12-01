import Foundation
import KernelCore
import ProviderPlayback
import SwiftUI

// MARK: - Repository

@MainActor
public protocol RepositoryManaging: AnyObject {
    var repositoryURL: URL? { get }
    var defaultRepositoryURL: URL? { get }
    var isAvailable: Bool { get }
    var recentRepositories: [RepositoryHistoryEntry] { get }

    func selectRepository(at url: URL) throws
    func removeFromHistory(url: URL)
    func prepareRepository() throws
    func validateRepository() throws
    func useDefaultRepository() throws

    #if os(macOS)
    func chooseRepository() throws
    #endif

    #if os(iOS)
    func chooseRepository(completion: @escaping (Result<URL, Error>) -> Void)
    #endif
}

public struct RepositoryHistoryEntry: Identifiable, Equatable, Codable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let lastUsedAt: Date

    public init(url: URL, lastUsedAt: Date) {
        self.url = url
        self.lastUsedAt = lastUsedAt
    }
}

// MARK: - HEVC decoder

@MainActor
public protocol HEVCDecoderPluginProviding: AnyObject {
    var player: AnyObject { get }
    var isHEVCSupported: Bool { get }
}

// MARK: - Plugin-owned UI contributions

public struct ContentContribution: Identifiable {
    public let id: String
    public let title: String
    public let view: AnyView

    public init(id: String, title: String, view: some View) {
        self.id = id
        self.title = title
        self.view = AnyView(view)
    }
}

@MainActor
public protocol ContentProviding: AnyObject {
    var contributions: [ContentContribution] { get }
}

public struct SidebarContribution: Identifiable {
    public let id: String
    public let title: String
    public let iconName: String
    public let view: AnyView

    public init(id: String, title: String, iconName: String, view: AnyView) {
        self.id = id
        self.title = title
        self.iconName = iconName
        self.view = view
    }
}

@MainActor
public protocol SidebarProviding: AnyObject {
    var contributions: [SidebarContribution] { get }
}

@MainActor
public struct ToolbarContributionContext {
    public let kernel: KernelCoreContainer

    public init(kernel: KernelCoreContainer) {
        self.kernel = kernel
    }
}

@MainActor
public struct ToolbarContribution: Identifiable {
    public let id: String
    public let makeView: @MainActor () -> AnyView

    public init<Content: View>(
        id: String,
        @ViewBuilder content: @escaping @MainActor () -> Content
    ) {
        self.id = id
        self.makeView = { AnyView(content()) }
    }
}

@MainActor
public protocol ToolbarContributing: AnyObject {
    func toolbarContributions(context: ToolbarContributionContext) -> [ToolbarContribution]
}
