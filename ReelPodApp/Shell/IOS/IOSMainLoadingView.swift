#if os(iOS)
import SwiftUI

struct MainLoadingView: View {
    var body: some View {
        ContentUnavailableView {
            Label(String(localized: "Loading", bundle: .main), systemImage: "ellipsis")
        }
    }
}
#endif
