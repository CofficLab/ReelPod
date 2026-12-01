#if os(iOS)
import SwiftUI

struct MainErrorView: View {
    let error: Error

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: "Failed to Launch", bundle: .main), systemImage: "exclamationmark.triangle")
        } description: {
            Text(error.localizedDescription)
        }
    }
}
#endif
