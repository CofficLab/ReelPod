import Foundation

public struct VideoMediaInfo: Codable, Hashable, Sendable {
    public let width: Int?
    public let height: Int?
    public let codec: String?

    public init(width: Int?, height: Int?, codec: String?) {
        self.width = width
        self.height = height
        self.codec = codec
    }

    public var aspectRatio: Double? {
        guard let width, let height, width > 0, height > 0 else {
            return nil
        }

        return Double(width) / Double(height)
    }

    public var formattedResolution: String {
        guard let width, let height, width > 0, height > 0 else {
            return String(localized: "Unknown", bundle: .module)
        }

        return "\(width) x \(height)"
    }

    public var formattedCodec: String {
        guard let codec, !codec.isEmpty else {
            return String(localized: "Unknown", bundle: .module)
        }

        return codec
    }
}
