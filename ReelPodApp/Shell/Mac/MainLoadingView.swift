#if os(macOS)
import Foundation
import SwiftUI

struct MainLoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("正在初始化...")
                .font(.headline)
        }
        .frame(width: 400, height: 300)
    }
}

// MARK: - 预览

#Preview("MainLoadingView") {
    MainLoadingView()
}
#endif
