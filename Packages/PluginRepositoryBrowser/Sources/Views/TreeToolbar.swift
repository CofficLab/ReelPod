import SwiftUI

struct TreeToolbar: View {
    let reloadTree: () -> Void

    var body: some View {
        HStack {
            Button {
                reloadTree()
            } label: {
                Label(String(localized: "Refresh", bundle: .module), systemImage: "arrow.clockwise")
            }
            .accessibilityIdentifier("reelpod.repositoryTreeRefreshButton")

            Spacer()
        }
        .labelStyle(.iconOnly)
        .padding(12)
        .background(.regularMaterial)
    }
}
