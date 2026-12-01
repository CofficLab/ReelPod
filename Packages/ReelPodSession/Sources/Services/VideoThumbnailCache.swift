import ReelPodDomain
import AVFoundation
import Foundation
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

public actor VideoThumbnailCache {
    public static let shared = VideoThumbnailCache()

    public init() {}

    private let generationLimiter = ThumbnailGenerationLimiter(limit: VideoThumbnailPolicy.maxConcurrentGenerations)
    private var cache: [URL: Data] = [:]
    private var inFlightTasks: [URL: Task<Data?, Never>] = [:]

    public func thumbnailData(for url: URL) async -> Data? {
        if let cached = cache[url] {
            return cached
        }

        if let inFlightTask = inFlightTasks[url] {
            return await inFlightTask.value
        }

        let task = Task {
            await generationLimiter.run {
                await Self.generateThumbnailData(for: url)
            }
        }
        inFlightTasks[url] = task

        guard let data = await task.value else {
            inFlightTasks[url] = nil
            return nil
        }

        inFlightTasks[url] = nil
        cache[url] = data
        return data
    }

    func clear() {
        inFlightTasks.values.forEach { $0.cancel() }
        inFlightTasks.removeAll()
        cache.removeAll()
    }

    private static func generateThumbnailData(for url: URL) async -> Data? {
        await Task.detached(priority: .utility) {
            guard !Task.isCancelled else { return nil }

            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 320, height: 180)

            guard let image = await Self.generateImage(
                with: generator,
                at: CMTime(seconds: 1, preferredTimescale: 600)
            ) else {
                return nil
            }

            return Self.jpegData(from: image)
        }.value
    }

    private static func generateImage(with generator: AVAssetImageGenerator, at time: CMTime) async -> CGImage? {
        await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { image, _, _ in
                continuation.resume(returning: image)
            }
        }
    }

    private static func jpegData(from image: CGImage) -> Data? {
        #if os(macOS)
        let representation = NSBitmapImageRep(cgImage: image)
        return representation.representation(using: .jpeg, properties: [.compressionFactor: 0.78])
        #elseif os(iOS)
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.78)
        #endif
    }
}

public enum VideoThumbnailPolicy {
    public static let maxConcurrentGenerations = 2
}

private actor ThumbnailGenerationLimiter {
    private let limit: Int
    private var activeCount = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        self.limit = max(1, limit)
    }

    func run<T: Sendable>(_ operation: @Sendable () async -> T) async -> T {
        await acquire()
        defer { release() }
        return await operation()
    }

    private func acquire() async {
        if activeCount < limit {
            activeCount += 1
            return
        }

        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    private func release() {
        if let waiter = waiters.first {
            waiters.removeFirst()
            waiter.resume()
        } else {
            activeCount = max(activeCount - 1, 0)
        }
    }
}
