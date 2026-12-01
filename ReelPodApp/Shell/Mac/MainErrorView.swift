#if os(macOS)
import Foundation
import SwiftUI

struct MainErrorView: View {
    let error: Error
    @State private var isCopied = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.red)
                Text(String(localized: "Failed to Launch", bundle: .main))
                    .font(.title)
                    .fontWeight(.semibold)
                GroupBox {
                    VStack(spacing: 12) {
                        Text(String(describing: type(of: error)))
                            .font(.headline)
                        Text(error.localizedDescription)
                            .font(.subheadline)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                        Button {
                            #if os(macOS)
                                let text = "Error: \(type(of: error))\n\(error.localizedDescription)"
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(text, forType: .string)
                            #endif
                            withAnimation { isCopied = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                withAnimation { isCopied = false }
                            }
                        } label: {
                            HStack {
                                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                                Text(isCopied
                                    ? String(localized: "Copied", bundle: .main)
                                    : String(localized: "Copy Error Info", bundle: .main))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.gray.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding()
                }
                .padding(.horizontal)
                #if os(macOS)
                    Button(String(localized: "Exit App", bundle: .main)) {
                        NSApplication.shared.terminate(nil)
                    }
                    .controlSize(.large)
                #endif
                Spacer()
            }
        }
        .frame(width: 500, height: 400)
    }
}

// MARK: - Preview

#Preview("MainErrorView") {
    MainErrorView(error: NSError(
        domain: "preview",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: String(localized: "This is a preview error message.", bundle: .main)]
    ))
}
#endif
