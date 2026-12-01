import SwiftUI
import KernelCore
import ProviderReelPod

#if os(iOS)
/// Repository settings view for iOS.
///
/// Shows the currently selected repository, the default iCloud repository, and
/// a list of recently used repositories. Mirrors the macOS layout but uses
/// iOS-native list/section styling.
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
        Form {
            // Current Repository
            Section {
                if let url = repositoryManager?.repositoryURL {
                    LabeledContent(String(localized: "Path", bundle: .module)) {
                        Text(url.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    LabeledContent(String(localized: "Path", bundle: .module)) {
                        Text(String(localized: "No repository selected", bundle: .module))
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    chooseRepository()
                } label: {
                    Label(String(localized: "ChooseFolder", bundle: .module), systemImage: "folder.badge.plus")
                }
                .disabled(repositoryManager == nil)

                Button {
                    try? repositoryManager?.useDefaultRepository()
                } label: {
                    Label(String(localized: "Use Default", bundle: .module), systemImage: "checkmark.circle")
                }
            } header: {
                Text(String(localized: "Current Repository", bundle: .module))
            }

            // Default Repository
            Section {
                if let defaultRepositoryURL {
                    LabeledContent(String(localized: "Path", bundle: .module)) {
                        Text(defaultRepositoryURL.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        useDefaultRepository()
                    } label: {
                        Label(String(localized: "Use Default", bundle: .module), systemImage: "checkmark.circle")
                    }
                    .disabled(isUsingDefaultRepository)
                } else {
                    Text(String(localized: "Default repository is unavailable", bundle: .module))
                        .foregroundStyle(.secondary)
                }

                if isUsingDefaultRepository {
                    Label(String(localized: "Current", bundle: .module), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                Text(String(localized: "Default Repository", bundle: .module))
            } footer: {
                Text(String(localized: "The default repository is synced via iCloud Drive.", bundle: .module))
            }

            // Repository History
            Section {
                if (repositoryManager?.recentRepositories.isEmpty ?? true) {
                    Text(String(localized: "No repository history", bundle: .module))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(repositoryManager?.recentRepositories ?? []) { entry in
                        RepositoryHistoryRow(
                            entry: entry,
                            isCurrent: entry.url == repositoryManager?.repositoryURL,
                            onSelect: {
                                try? repositoryManager?.selectRepository(at: entry.url)
                            }
                        )
                    }
                    .onDelete { indexSet in
                        let entries = repositoryManager?.recentRepositories ?? []
                        for index in indexSet {
                            repositoryManager?.removeFromHistory(url: entries[index].url)
                        }
                    }
                }
            } header: {
                Text(String(localized: "Repository History", bundle: .module))
            }
        }
        .navigationTitle(String(localized: "Repository", bundle: .module))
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

    private func chooseRepository() {
        // iOS uses a callback-based variant because `UIDocumentPickerViewController`
        // delivers its selection asynchronously via a delegate.
        repositoryManager?.chooseRepository { result in
            switch result {
            case .success:
                errorMessage = nil
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// History row for iOS - displays a single past repository entry.
struct RepositoryHistoryRow: View {
    let entry: RepositoryHistoryEntry
    let isCurrent: Bool
    let onSelect: () -> Void

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: isCurrent ? "externaldrive.fill" : "externaldrive")
                    .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.url.lastPathComponent)
                        .font(.body)
                        .foregroundStyle(.primary)

                    Text(String(localized: "Last used: \(Self.dateFormatter.string(from: entry.lastUsedAt))", bundle: .module))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isCurrent {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isCurrent)
    }
}
#endif
