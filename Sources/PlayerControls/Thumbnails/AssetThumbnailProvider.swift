@preconcurrency import AVFoundation
import CoreGraphics
import Foundation

/// Grabs scrubbing thumbnails from a local or progressive-download asset with
/// `AVAssetImageGenerator`, one per `interval` seconds, and keeps recent ones in memory.
///
/// HTTP Live Streaming assets have no frames the generator can read; for those the provider
/// returns `nil` and the bubble shows the time only. Serve trick-play images through your own
/// `ThumbnailProvider` instead.
public actor AssetThumbnailProvider: ThumbnailProvider {
    private let generator: AVAssetImageGenerator
    private let timeline: ThumbnailTimeline
    private let cacheLimit: Int
    private var cache: [TimeInterval: Thumbnail] = [:]
    private var order: [TimeInterval] = []

    /// - Parameters:
    ///   - asset: The asset to read frames from.
    ///   - interval: Seconds between thumbnails.
    ///   - maximumSize: The largest image size in pixels.
    ///   - cacheLimit: How many thumbnails stay in memory.
    public init(
        asset: AVAsset,
        interval: TimeInterval = 10,
        maximumSize: CGSize = CGSize(width: 480, height: 270),
        cacheLimit: Int = 120
    ) {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maximumSize
        let tolerance = CMTime(seconds: max(0.1, interval / 2), preferredTimescale: 600)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        self.generator = generator
        timeline = ThumbnailTimeline(interval: interval)
        self.cacheLimit = max(1, cacheLimit)
    }

    /// Creates a provider for the file or URL at `url`.
    public init(url: URL, interval: TimeInterval = 10) {
        self.init(asset: AVURLAsset(url: url), interval: interval)
    }

    public func thumbnail(at time: TimeInterval) async -> Thumbnail? {
        let key = timeline.key(for: time)
        if let cached = cache[key] {
            return cached
        }
        let requested = CMTime(seconds: key, preferredTimescale: 600)
        let thumbnail: Thumbnail? = await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: requested) { image, _, _ in
                continuation.resume(returning: image.map { Thumbnail(image: $0, time: key) })
            }
        }
        if let thumbnail {
            store(thumbnail, for: key)
        }
        return thumbnail
    }

    private func store(_ thumbnail: Thumbnail, for key: TimeInterval) {
        if cache[key] == nil {
            order.append(key)
        }
        cache[key] = thumbnail
        while order.count > cacheLimit {
            cache[order.removeFirst()] = nil
        }
    }
}
