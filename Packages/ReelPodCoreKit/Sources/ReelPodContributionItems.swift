import SwiftUI

@MainActor
public struct ReelPodToolbarItem: Identifiable {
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
public struct ReelPodStatusBarItem: Identifiable {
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
