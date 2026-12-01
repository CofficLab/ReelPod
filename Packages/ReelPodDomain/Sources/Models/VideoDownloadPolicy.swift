import Foundation

public struct VideoDownloadPolicy: Equatable, Sendable {
    public let allowsCellularDownloads: Bool

    public init(allowsCellularDownloads: Bool) {
        self.allowsCellularDownloads = allowsCellularDownloads
    }

    public func decision(for network: NetworkCost) -> VideoDownloadDecision {
        if network.isExpensive && !allowsCellularDownloads {
            return .blocked(
                String(localized: "Cellular downloads are disabled. Connect to Wi-Fi or enable cellular downloads in Settings before downloading this video from iCloud Drive.", bundle: .module)
            )
        }

        return .allowed
    }
}

public struct NetworkCost: Equatable, Sendable {
    public let isExpensive: Bool

    public init(isExpensive: Bool) {
        self.isExpensive = isExpensive
    }
}

public enum VideoDownloadDecision: Equatable, Sendable {
    case allowed
    case blocked(String)
}
