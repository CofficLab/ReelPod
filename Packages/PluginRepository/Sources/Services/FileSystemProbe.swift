import Foundation

/// Cross-platform-aware filesystem probes that work for both plain
/// POSIX paths and File Provider URLs (iCloud Drive, Dropbox, "Files"
/// document providers on iOS).
///
/// The naive `FileManager.default.fileExists(atPath:)` only sees what
/// the local disk has cached right now — it returns `false` for iCloud
/// Drive content that hasn't been downloaded yet, or for any
/// security-scoped URL whose access scope has not been opened.
///
/// To answer "is this folder reachable / a directory?" we delegate to
/// the system file coordinator, which knows how to talk to File
/// Providers, kick off downloads, and surface real errors.
///
/// All entry points are `@MainActor` to keep callers consistent with
/// the rest of the plugin.
@MainActor
enum FileSystemProbe {

    /// Status returned by `probeDirectory(at:)`.
    ///
    /// We deliberately do not carry an `Error` directly — that would
    /// force callers into `NSError`-based equality, which is not
    /// appropriate for value semantics. Instead `inaccessible` only
    /// carries the underlying `(domain, code)` tuple so two probes
    /// against the same failed URL still compare equal.
    enum DirectoryStatus: Equatable {
        case directory
        case missing
        case notADirectory
        case inaccessible(domain: String, code: Int)
    }

    /// Probe whether `url` points at an existing directory, using
    /// `NSFileCoordinator` so File Provider URLs (iCloud Drive, etc.)
    /// are coerced into actually fetching their state.
    static func probeDirectory(at url: URL) -> DirectoryStatus {
        guard url.isFileURL else { return .notADirectory }

        // The `error:` parameter is read at call start; the
        // coordinator either writes the pointee on failure or leaves
        // it nil on success. Reading after the call returns reflects
        // the final value synchronously.
        var coordinationError: NSError?
        var status: DirectoryStatusBox.InitialValue = .missing

        let coordinator = NSFileCoordinator()
        coordinator.coordinate(
            readingItemAt: url,
            options: [],
            error: &coordinationError
        ) { readURL in
            do {
                let values = try readURL.resourceValues(forKeys: [
                    .isDirectoryKey,
                    .canonicalPathKey
                ])
                if values.isDirectory == true {
                    status = .directory
                } else if values.canonicalPath != nil {
                    // Resource exists but is not a directory.
                    status = .notADirectory
                } else {
                    status = .missing
                }
            } catch {
                let nsError = error as NSError
                status = .error(domain: nsError.domain, code: nsError.code)
            }
        }

        if let error = coordinationError {
            return .inaccessible(domain: error.domain, code: error.code)
        }
        switch status {
        case .directory: return .directory
        case .missing: return .missing
        case .notADirectory: return .notADirectory
        case .error(let domain, let code): return .inaccessible(domain: domain, code: code)
        }
    }

    /// Short-lived probe that only answers "is anything reachable at
    /// this URL?".
    static func isReachable(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        var coordinationError: NSError?
        let state = ReachabilityStateBox()

        let coordinator = NSFileCoordinator()
        coordinator.coordinate(
            readingItemAt: url,
            options: [],
            error: &coordinationError
        ) { readURL in
            do {
                _ = try readURL.checkResourceIsReachable()
                state.reached = true
            } catch {
                state.reached = false
            }
        }
        return state.reached && coordinationError == nil
    }

    /// Ensure the directory at `url` exists, creating it (with
    /// intermediates) when missing.
    @discardableResult
    static func ensureDirectory(at url: URL) throws -> DirectoryStatus {
        let status = probeDirectory(at: url)
        switch status {
        case .directory:
            return .directory
        case .notADirectory:
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteUnknownError,
                userInfo: [
                    NSLocalizedDescriptionKey: "Path exists but is not a directory: \(url.path)"
                ]
            )
        case .missing, .inaccessible:
            var coordinationError: NSError?
            let writeErrorBox = NSErrorBox()
            let coordinator = NSFileCoordinator()
            coordinator.coordinate(
                writingItemAt: url,
                options: .forMerging,
                error: &coordinationError
            ) { writeURL in
                do {
                    try FileManager.default.createDirectory(
                        at: writeURL,
                        withIntermediateDirectories: true
                    )
                } catch {
                    writeErrorBox.storage = error as NSError
                }
            }
            if let error = coordinationError ?? writeErrorBox.storage {
                throw error
            }
            return .directory
        }
    }
}

/// Replacement for a `var status: DirectoryStatus?` in the closure
/// above. We can't freely write to such a `var` from inside the
/// `NSFileCoordinator` closure under Swift 6 because the inout
/// binding shares write access with the coordinator's `error:`
/// inout. Using an enum with three meaningful cases plus an
/// `error(domain:code:)` case keeps everything through plain
/// non-pointer values.
private enum DirectoryStatusBox {
    enum InitialValue {
        case directory
        case missing
        case notADirectory
        case error(domain: String, code: Int)
    }
}

/// Mutable holder for the reachability result. Used by `isReachable`
/// so we can capture-by-reference inside the coordinator closure
/// rather than write to an inout binding that would conflict with
/// `error:`.
private final class ReachabilityStateBox {
    var reached: Bool = false
}

/// Box for the optional `NSError` written by `NSFileCoordinator`.
/// Used in `ensureDirectory` so the closure can both write to it (on
/// a nested throw) and have the caller observe the final value
/// without conflicting with the coordinator's inout `error:` binding.
private final class NSErrorBox {
    var storage: NSError?
}
