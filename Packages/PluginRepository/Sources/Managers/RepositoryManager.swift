import Foundation
import KernelCore
import ProviderReelPod
import ReelPodSuperLogKit
import os
#if os(macOS)
import AppKit
#endif
#if os(iOS)
import UIKit
import UniformTypeIdentifiers
#endif

/// RepositoryManager 负责实现 RepositoryManaging 协议。
///
/// 核心逻辑委托给 Services 目录下的各个组件：
/// - `RepositoryLocator`: iCloud 定位
/// - `RepositoryValidator`: 路径验证
/// - `RepositoryHistoryManager`: 历史管理
/// - `RepositoryStore`: 持久化
/// - `SecureBookmarkStore` (iOS): Security-Scoped Bookmark 持久化
@MainActor
final class RepositoryManager: RepositoryManaging, ObservableObject, SuperLog {
    nonisolated static let emoji = "📁"
    nonisolated static let author = "RepositoryManager"
    nonisolated static let verbose = true
    nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.repository.manager")

    // MARK: - RepositoryManaging

    @Published public private(set) var repositoryURL: URL?
    @Published public private(set) var recentRepositories: [RepositoryHistoryEntry] = []

    private var store: RepositoryStore?
    private var locator: RepositoryLocator?
    private var validator: RepositoryValidator?
    private var historyManager: RepositoryHistoryManager?

    #if os(iOS)
    /// Persists Security-Scoped Bookmarks in the iOS keychain so the
    /// previously chosen folder remains accessible across launches.
    private var secureBookmarkStore: SecureBookmarkStore?
    /// The currently adopted security-scoped resource. Always paired
    /// by `adoptScope(for:)` after `probeDirectoryAfterStart(at:)`
    /// has already validated the URL.
    private var accessingCurrentURL: (url: URL, started: Bool)?
    #endif

    public var defaultRepositoryURL: URL? {
        locator?.defaultRepositoryURL
    }

    public var isAvailable: Bool {
        repositoryURL != nil
    }

    // MARK: - Initialization

    public init() {}

    func configure(
        kernel: KernelCoreContainer,
        repositoryOverrideURL: URL? = nil
    ) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)开始配置 RepositoryManager")
        }

        guard let storage = kernel.storage else {
            if Self.verbose {
                Self.logger.error("\(Self.t)未找到 Storage 服务，仓库功能不可用")
            }
            throw RepositoryError.storageRequired
        }
        if Self.verbose {
            Self.logger.info("\(Self.t)已获取 Storage 服务")
        }
        self.store = RepositoryStore(storage: storage)

        self.locator = RepositoryLocator(repositoryOverrideURL: repositoryOverrideURL)
        if Self.verbose {
            if let defaultURL = locator?.defaultRepositoryURL {
                Self.logger.info("\(Self.t)iCloud 默认仓库位置: \(defaultURL.path)")
            } else {
                Self.logger.warning("\(Self.t)iCloud 不可用，无法获取默认仓库位置")
            }
        }

        self.validator = RepositoryValidator()
        if Self.verbose {
            Self.logger.info("\(Self.t)验证器已初始化")
        }

        self.historyManager = RepositoryHistoryManager(store: store, locator: locator!)
        if Self.verbose {
            Self.logger.info("\(Self.t)历史管理器已初始化")
        }

        #if os(iOS)
        self.secureBookmarkStore = SecureBookmarkStore()
        #endif

        let (recent, url) = historyManager!.restore()
        if let repositoryOverrideURL {
            // UI tests must be hermetic: never reuse a user's persisted iCloud
            // repository when a deterministic fixture directory was injected.
            self.recentRepositories = []
            self.repositoryURL = repositoryOverrideURL
        } else {
            self.recentRepositories = recent
            self.repositoryURL = url
        }

        #if os(iOS)
        // 历史先就地探测一下，确认当前 URL 真的可读（很多 iCloud 路径
        // 历史里都存在，但需要重新拿一次 scope 才知道这次启动是否真能
        // 访问）。失败就直接走 bookMark 的恢复路径，不要在这里抛错。
        if let initialURL = self.repositoryURL {
            do {
                try probeDirectoryAfterStart(at: initialURL)
                adoptScope(for: initialURL)
            } catch {
                if Self.verbose {
                    Self.logger.warning("\(Self.t)启动时历史 URL 探测失败: \(initialURL.path) (\(error.localizedDescription))")
                }
            }
        }
        promoteBookmarkResolvedURLIfAvailable()
        #endif

        if Self.verbose {
            if let url {
                Self.logger.info("\(Self.t)仓库初始化完成: \(url.path)")
            } else {
                Self.logger.warning("\(Self.t)仓库初始化完成: 暂无有效仓库")
            }
            Self.logger.info("\(Self.t)历史记录数量: \(recent.count)")
        }
    }

    // MARK: - RepositoryManaging

    public func selectRepository(at url: URL) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)正在选择仓库: \(url.path)")
        }

        // 先把 scope 撑起来再 probe —— iOS 上 file-coordinator 协调读
        // 没有 active scope 时会回 `NSFileReadNoPermissionError (257)`，
        // 即使 URL 来自 picker。这正是过去的 bug。
        try probeDirectoryAfterStart(at: url)

        self.recentRepositories = historyManager!.updateHistory(currentURL: url, recentRepositories: recentRepositories)

        #if os(iOS)
        // probe 已通过 —— 把这个 URL 升格为当前 scope。
        adoptScope(for: url)
        persistBookmarkIfPossible(for: url)
        #endif

        self.repositoryURL = url

        if Self.verbose {
            Self.logger.info("\(Self.t)仓库选择成功: \(url.path)")
        }
    }

    public func removeFromHistory(url: URL) {
        self.recentRepositories = historyManager!.removeFromHistory(url: url, recentRepositories: recentRepositories)

        if repositoryURL == url {
            repositoryURL = nil
            #if os(iOS)
            releaseAdoptedScope()
            if let store = secureBookmarkStore {
                try? store.remove(.currentRepository)
            }
            #endif
        }
    }

    public func prepareRepository() throws {
        try validator?.prepare(url: repositoryURL)
    }

    public func validateRepository() throws {
        try validator?.validate(url: repositoryURL)
    }

    func useDefaultRepository() throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)使用默认仓库")
        }
        guard let defaultRepositoryURL else {
            if Self.verbose {
                Self.logger.error("\(Self.t)默认仓库不可用")
            }
            throw RepositoryError.defaultRepositoryUnavailable
        }

        _ = try? FileSystemProbe.ensureDirectory(at: defaultRepositoryURL)
        try selectRepository(at: defaultRepositoryURL)
    }

    #if os(macOS)
    func chooseRepository() throws {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "ChoosePrompt", bundle: .module)
        panel.message = String(localized: "Select the video repository folder", bundle: .module)

        if panel.runModal() == .OK, let url = panel.url {
            try selectRepository(at: url)
        }
    }
    #endif

    #if os(iOS)
    func chooseRepository(completion: @escaping (Result<URL, Error>) -> Void) {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true

        let delegate = DocumentPickerDelegate { url in
            // `startAccessing` / `stopAccessing` 生命周期完全交给
            // `selectRepository` —— 它先 start 再 probe 再 adopt。
            // 这里不要提前 start，否则会与 manager 内部 stop 形成竞争。
            guard let url else {
                completion(.failure(RepositoryError.pathNotExists("Picker returned no URL")))
                return
            }

            do {
                try self.selectRepository(at: url)
                completion(.success(url))
            } catch {
                completion(.failure(error))
            }
        }

        picker.delegate = delegate
        DocumentPickerDelegateStore.shared.keep(delegate)

        guard let presenter = Self.topViewController() else {
            completion(.failure(RepositoryError.pathNotExists("No view controller to present the picker")))
            return
        }
        presenter.present(picker, animated: true)
    }
    #endif

    // MARK: - Helpers

    /// Probe that the directory at `url` is real, callable, and that
    /// the calling process has read access to it.
    ///
    /// On iOS this means **starting the security-scoped resource
    /// first, then running the system file coordinator**. Skipping
    /// that order yields `NSFileReadNoPermissionError (257)` for
    /// `UIDocumentPickerViewController` / iCloud Drive folders — even
    /// when the user just picked the folder in the picker.
    ///
    /// The start/stop are balanced via `defer` and run in a throwaway
    /// scope: this method does not commit the scope to
    /// `accessingCurrentURL`. Use `adoptScope(for:)` for that, only
    /// after a successful probe (called from `selectRepository`).
    ///
    /// On non-iOS platforms the method is a thin shim around
    /// `FileSystemProbe.probeDirectory`. Keeping it non-conditional
    /// lets `selectRepository(at:)` invoke the same name everywhere.
    private func probeDirectoryAfterStart(at url: URL) throws {
        #if os(iOS)
        let didStart = url.startAccessingSecurityScopedResource()
        defer {
            if didStart {
                url.stopAccessingSecurityScopedResource()
            }
        }
        #endif

        switch FileSystemProbe.probeDirectory(at: url) {
        case .directory:
            return
        case .notADirectory:
            if Self.verbose {
                Self.logger.error("\(Self.t)路径不是目录: \(url.path)")
            }
            throw RepositoryError.notDirectory(url.path)
        case .missing:
            if Self.verbose {
                Self.logger.error("\(Self.t)路径不存在: \(url.path)")
            }
            throw RepositoryError.pathNotExists(url.path)
        case .inaccessible(let domain, let code):
            if Self.verbose {
                Self.logger.error("\(Self.t)无法访问路径: \(url.path) (\(domain)/\(code))")
            }
            throw NSError(domain: domain, code: code)
        }
    }

    // MARK: - iOS-only helpers

    #if os(iOS)
    /// Promote `url` to the active security-scoped resource. Stops
    /// whatever was there before exactly once. Must only be called
    /// after `probeDirectoryAfterStart(at:)` for the same URL has
    /// succeeded.
    private func adoptScope(for url: URL) {
        let didStart = url.startAccessingSecurityScopedResource()
        if let previous = accessingCurrentURL, previous.started {
            previous.url.stopAccessingSecurityScopedResource()
        }
        accessingCurrentURL = (url, didStart)
    }

    /// Release whatever scope is currently adopted. Idempotent.
    private func releaseAdoptedScope() {
        if let previous = accessingCurrentURL, previous.started {
            previous.url.stopAccessingSecurityScopedResource()
        }
        accessingCurrentURL = nil
    }

    /// Try to mint and store a Security-Scoped Bookmark for the URL
    /// the user just picked. Failures are non-fatal — we still keep
    /// the URL in history.json and the user can re-pick next launch.
    private func persistBookmarkIfPossible(for url: URL) {
        guard let store = secureBookmarkStore else { return }
        do {
            let bookmark = try url.bookmarkData(
                options: .minimalBookmark,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            try store.save(bookmark, for: .currentRepository)
        } catch {
            if Self.verbose {
                Self.logger.warning("\(Self.t)无法为所选 URL 创建 bookmark: \(error.localizedDescription)")
            }
        }
    }

    /// If the keychain holds a bookmark, resolve it and validate the
    /// resulting URL — adopting it if reachable, clearing it
    /// otherwise. Behaviour summary:
    ///
    /// - No stored bookmark → no-op (history stays authoritative).
    /// - Stored bookmark resolves and probe succeeds → that URL
    ///   becomes the current repository with a fresh security scope.
    /// - Stored bookmark resolves but probe fails → drop the bookmark
    ///   and let history's choice (if any) stay as the current URL.
    /// - `isStale == true` → re-mint a bookmark for the same URL after
    ///   a successful probe.
    private func promoteBookmarkResolvedURLIfAvailable() {
        guard let store = secureBookmarkStore else { return }

        let stored: Data
        do {
            guard let data = try store.load(.currentRepository) else { return }
            stored = data
        } catch {
            if Self.verbose {
                Self.logger.warning("\(Self.t)读取 Keychain bookmark 失败: \(error.localizedDescription)")
            }
            return
        }

        let resolvedURL: URL
        let isStale: Bool
        do {
            (resolvedURL, isStale) = try store.resolveURL(from: stored)
        } catch {
            if Self.verbose {
                Self.logger.warning("\(Self.t)解析 Keychain bookmark 失败: \(error.localizedDescription)")
            }
            try? store.remove(.currentRepository)
            return
        }

        do {
            try probeDirectoryAfterStart(at: resolvedURL)
            adoptScope(for: resolvedURL)
            if repositoryURL?.standardizedFileURL != resolvedURL.standardizedFileURL {
                self.recentRepositories = historyManager!.updateHistory(
                    currentURL: resolvedURL,
                    recentRepositories: recentRepositories
                )
            }
            self.repositoryURL = resolvedURL
            if isStale {
                persistBookmarkIfPossible(for: resolvedURL)
            }
            if Self.verbose {
                Self.logger.info("\(Self.t)从 Keychain bookmark 恢复仓库: \(resolvedURL.path)")
            }
        } catch {
            if Self.verbose {
                Self.logger.warning("\(Self.t)bookmark 已解析但路径不可访问: \(resolvedURL.path) (\(error.localizedDescription))")
            }
            try? store.remove(.currentRepository)
        }
    }
    #endif
}

#if os(iOS)
/// Delegate that captures the folder URL selected by the user.
final class DocumentPickerDelegate: NSObject, UIDocumentPickerDelegate {
    private let completion: (URL?) -> Void

    init(completion: @escaping (URL?) -> Void) {
        self.completion = completion
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        completion(urls.first)
        DocumentPickerDelegateStore.shared.release(self)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        completion(nil)
        DocumentPickerDelegateStore.shared.release(self)
    }
}

/// Holds picker delegates so they're not deallocated mid-presentation.
final class DocumentPickerDelegateStore: @unchecked Sendable {
    static let shared = DocumentPickerDelegateStore()
    private var delegates: [ObjectIdentifier: DocumentPickerDelegate] = [:]
    private let lock = NSLock()

    func keep(_ delegate: DocumentPickerDelegate) {
        lock.lock()
        defer { lock.unlock() }
        delegates[ObjectIdentifier(delegate)] = delegate
    }

    func release(_ delegate: DocumentPickerDelegate) {
        lock.lock()
        defer { lock.unlock() }
        delegates.removeValue(forKey: ObjectIdentifier(delegate))
    }
}
#endif

#if os(iOS)
extension RepositoryManager {
    /// Find the topmost view controller to present a modal from.
    static func topViewController() -> UIViewController? {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first,
              var top = window.rootViewController else {
            return nil
        }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}
#endif
