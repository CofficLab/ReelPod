import SwiftUI

/// Allows plugins to present sheets without knowing about the host view.
@MainActor
public final class ReelPodSheetPresenter: ObservableObject {
    @Published public var isPresented = false
    @Published public var sheetContent: AnyView?

    public init() {}

    public func present<Content: View>(@ViewBuilder content: () -> Content) {
        sheetContent = AnyView(content())
        isPresented = true
    }

    public func dismiss() {
        isPresented = false
        sheetContent = nil
    }
}
