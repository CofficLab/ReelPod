import SwiftUI
import KernelCore
import LumiUI
import ProviderReelPod

#if os(macOS)
/// Repository 设置视图
struct RepositorySettingsView: View {
    let kernel: KernelCoreContainer
    @State private var defaultRepositoryURL: URL?
    @State private var errorMessage: String?
    
    private var repositoryManager: (any RepositoryManaging)? {
        kernel.repositoryManager
    }

    private var isUsingDefaultRepository: Bool {
        guard let current = repositoryManager?.repositoryURL?.standardizedFileURL,
              let defaultURL = defaultRepositoryURL?.standardizedFileURL else {
            return false
        }
        return current == defaultURL
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // 当前仓库
            VStack(alignment: .leading, spacing: 12) {
                Text(String(localized: "Current Repository", bundle: .module))
                    .font(.title3)
                    .fontWeight(.semibold)
                
                HStack {
                    Image(systemName: "externaldrive")
                        .foregroundColor(.accentColor)
                    
                    Text(repositoryManager?.repositoryURL?.path ?? String(localized: "No repository selected", bundle: .module))
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(repositoryManager?.repositoryURL != nil ? .primary : .secondary)
                    
                    Spacer()
                    
                    if let url = repositoryManager?.repositoryURL {
                        AppIconButton(systemImage: "folder") {
                            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.path)
                        }
                        .help(Text(String(localized: "Show in Finder", bundle: .module)))
                    }
                }
                .padding(12)
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(8)
                
                HStack {
                    AppButton(
                        String(localized: "ChooseButton", bundle: .module),
                        systemImage: "folder.badge.plus",
                        size: .small
                    ) {
                        try? repositoryManager?.chooseRepository()
                    }
                    
                    Spacer()
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                Text(String(localized: "Default Repository", bundle: .module))
                    .font(.title3)
                    .fontWeight(.semibold)

                HStack {
                    Image(systemName: "icloud")
                        .foregroundColor(.accentColor)

                    Text(defaultRepositoryURL?.path ?? String(localized: "Default repository is unavailable", bundle: .module))
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(defaultRepositoryURL != nil ? .primary : .secondary)

                    Spacer()

                    if let defaultRepositoryURL {
                        AppIconButton(systemImage: "folder") {
                            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: defaultRepositoryURL.path)
                        }
                        .help(Text(String(localized: "Show in Finder", bundle: .module)))
                    }
                }
                .padding(12)
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(8)

                HStack {
                    AppButton(
                        String(localized: "Use Default", bundle: .module),
                        systemImage: "checkmark.circle",
                        size: .small
                    ) {
                        useDefaultRepository()
                    }
                    .disabled(defaultRepositoryURL == nil || isUsingDefaultRepository)

                    if isUsingDefaultRepository {
                        Label(String(localized: "Current", bundle: .module), systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }

                    Spacer()
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            
            Divider()
            
            // 历史记录
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(String(localized: "Repository History", bundle: .module))
                        .font(.title3)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    if !(repositoryManager?.recentRepositories.isEmpty ?? true) {
                        Button {
                            // 清空历史
                            for entry in repositoryManager?.recentRepositories ?? [] {
                                repositoryManager?.removeFromHistory(url: entry.url)
                            }
                        } label: {
                            Label(String(localized: "Clear", bundle: .module), systemImage: "trash")
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.red)
                    }
                }
                
                if repositoryManager?.recentRepositories.isEmpty ?? true {
                    VStack(spacing: 12) {
                        Image(systemName: "clock")
                            .font(.system(size: 48))
                            .foregroundStyle(.tertiary)
                        
                        Text(String(localized: "No repository history", bundle: .module))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                } else {
                    VStack(spacing: 8) {
                        ForEach(repositoryManager?.recentRepositories ?? []) { entry in
                            RepositoryHistoryRow(
                                entry: entry,
                                isCurrent: entry.url == repositoryManager?.repositoryURL,
                                onSelect: {
                                    try? repositoryManager?.selectRepository(at: entry.url)
                                },
                                onRemove: {
                                    repositoryManager?.removeFromHistory(url: entry.url)
                                }
                            )
                        }
                    }
                }
            }
            
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            defaultRepositoryURL = repositoryManager?.defaultRepositoryURL
        }
    }

    private func useDefaultRepository() {
        do {
            try repositoryManager?.useDefaultRepository()
            defaultRepositoryURL = repositoryManager?.defaultRepositoryURL
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 历史记录行
struct RepositoryHistoryRow: View {
    let entry: RepositoryHistoryEntry
    let isCurrent: Bool
    let onSelect: () -> Void
    let onRemove: () -> Void
    
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isCurrent ? "externaldrive.fill" : "externaldrive")
                .foregroundColor(isCurrent ? .accentColor : .secondary)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.url.lastPathComponent)
                    .font(.body)
                    .fontWeight(isCurrent ? .semibold : .regular)
                
                Text(entry.url.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                
                Text(String(localized: "Last used: \(Self.dateFormatter.string(from: entry.lastUsedAt))", bundle: .module))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            
            Spacer()
            
            if !isCurrent {
                        AppIconButton(systemImage: "xmark.circle.fill") {
                            onRemove()
                        }
                        .help(Text(String(localized: "Remove from history", bundle: .module)))
            } else {
                Label(String(localized: "Current", bundle: .module), systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
        .contentShape(Rectangle())
        .onTapGesture {
            if !isCurrent {
                onSelect()
            }
        }
    }
}
#endif
