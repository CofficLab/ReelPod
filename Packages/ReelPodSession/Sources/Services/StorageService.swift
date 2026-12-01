import Foundation

@MainActor
final class StorageService {
    let provider: StorageProvider
    let fileSystem: FileSystemProviding

    init(
        provider: StorageProvider = StorageProvider.uiTestingProvider() ?? StorageProvider(),
        fileSystem: FileSystemProviding = DefaultFileSystemProvider()
    ) {
        self.provider = provider
        self.fileSystem = fileSystem
    }
}
