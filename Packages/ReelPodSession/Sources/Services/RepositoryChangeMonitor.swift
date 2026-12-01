import ReelPodDomain
import Foundation

final class RepositoryChangeMonitor: @unchecked Sendable {
    private let queue: DispatchQueue
    private var source: DispatchSourceFileSystemObject?
    private var fileDescriptor: CInt = -1

    init(label: String = "ReelPod.RepositoryChangeMonitor") {
        queue = DispatchQueue(label: label)
    }

    deinit {
        stop()
    }

    func startMonitoring(url: URL, onChange: @escaping @Sendable () -> Void) {
        stop()

        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else { return }

        fileDescriptor = descriptor
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .delete, .rename, .extend, .attrib],
            queue: queue
        )

        source.setEventHandler(handler: onChange)
        source.setCancelHandler { [descriptor] in
            close(descriptor)
        }
        source.resume()
        self.source = source
    }

    func stop() {
        source?.setEventHandler {}
        source?.cancel()
        source = nil
        fileDescriptor = -1
    }
}
