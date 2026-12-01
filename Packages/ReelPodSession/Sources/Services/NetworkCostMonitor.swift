import ReelPodDomain
import Foundation
#if os(iOS)
import Network
#endif

final class NetworkCostMonitor: @unchecked Sendable {
    static let shared = NetworkCostMonitor()

    #if os(iOS)
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "ReelPod.NetworkCostMonitor")
    private let lock = NSLock()
    private var latestCost = NetworkCost(isExpensive: false)
    #endif

    var currentCost: NetworkCost {
        #if os(iOS)
        lock.lock()
        defer { lock.unlock() }
        return latestCost
        #else
        return NetworkCost(isExpensive: false)
        #endif
    }

    private init() {
        #if os(iOS)
        monitor.pathUpdateHandler = { [weak self] path in
            self?.setCost(NetworkCost(isExpensive: path.isExpensive))
        }
        monitor.start(queue: queue)
        #endif
    }

    #if os(iOS)
    private func setCost(_ cost: NetworkCost) {
        lock.lock()
        latestCost = cost
        lock.unlock()
    }
    #endif
}
