import Foundation
import ReelPodDomain

@MainActor
final class ReelPodEventCenter {
    typealias Handler = (ReelPodEvent) -> Void

    static let shared = ReelPodEventCenter()

    private var handlers: [UUID: Handler] = [:]

    @discardableResult
    func subscribe(_ handler: @escaping Handler) -> UUID {
        let token = UUID()
        handlers[token] = handler
        return token
    }

    func unsubscribe(_ token: UUID) {
        handlers[token] = nil
    }

    func publish(_ event: ReelPodEvent) {
        handlers.values.forEach { $0(event) }
    }
}
