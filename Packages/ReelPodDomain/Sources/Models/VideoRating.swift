import Foundation

public struct VideoRating: Codable, Hashable, Sendable {
    public let value: Int

    public init?(_ value: Int) {
        guard Self.allowedValues.contains(value) else { return nil }
        self.value = value
    }

    public static let allowedValues = 1...5

    public var title: String {
        value == 1
            ? String(localized: "1 star", bundle: .module)
            : String(format: String(localized: "%d stars", bundle: .module), value)
    }

    public var symbolText: String {
        String(repeating: "*", count: value)
    }
}
