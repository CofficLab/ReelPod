import ReelPodDomain
import Foundation

public final class VideoPlayerResourceBag {
    public init() {}

    private var cleanupActions: [() -> Void] = []
    private(set) var isTornDown = false

    func insert(_ cleanupAction: @escaping () -> Void) {
        if isTornDown {
            cleanupAction()
        } else {
            cleanupActions.append(cleanupAction)
        }
    }

    func tearDown() {
        guard !isTornDown else { return }

        isTornDown = true
        let actions = Array(cleanupActions.reversed())
        cleanupActions.removeAll()
        actions.forEach { $0() }
    }

    deinit {
        tearDown()
    }
}
