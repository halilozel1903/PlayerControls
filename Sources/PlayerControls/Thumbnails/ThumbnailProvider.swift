import CoreGraphics
import Foundation

/// A preview image of the video at a time, shown in the bubble above the scrubber.
public struct Thumbnail: @unchecked Sendable, Hashable {
    // CGImage is immutable, so sharing it across actors is safe.
    public let image: CGImage
    /// The time the image was taken at, in seconds.
    public let time: TimeInterval

    public init(image: CGImage, time: TimeInterval) {
        self.image = image
        self.time = time
    }

    public static func == (lhs: Thumbnail, rhs: Thumbnail) -> Bool {
        lhs.time == rhs.time && lhs.image === rhs.image
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(time)
        hasher.combine(ObjectIdentifier(image))
    }
}

/// Supplies scrubbing thumbnails.
///
/// `AssetThumbnailProvider` grabs frames from an `AVAsset`; `PreviewThumbnailProvider` draws
/// generated landscapes for previews and screenshots. Conform your own type to serve trick-play
/// sprites or images from your CDN.
public protocol ThumbnailProvider: Sendable {
    /// The thumbnail for `time`, or `nil` when none is available.
    func thumbnail(at time: TimeInterval) async -> Thumbnail?
}

/// Maps any time to the time of the thumbnail that represents it, so neighbouring scrub
/// positions share one image and one request.
public struct ThumbnailTimeline: Hashable, Sendable {
    /// Seconds between thumbnails.
    public var interval: TimeInterval

    public init(interval: TimeInterval = 10) {
        self.interval = max(0.1, interval)
    }

    /// The thumbnail time for `time`: rounded down to the interval and kept inside the duration.
    /// A `duration` of `0` means unknown and only clamps at zero.
    public func key(for time: TimeInterval, duration: TimeInterval = 0) -> TimeInterval {
        let clamped = TimelineMath.clamp(time, duration: duration)
        var key = (clamped / interval).rounded(.down) * interval
        if duration > 0, key >= duration {
            // The very end has no frame; use the last full interval instead.
            key = max(0, ((duration - 0.001) / interval).rounded(.down) * interval)
        }
        return key
    }

    /// Every thumbnail time for a video of `duration` seconds, for prefetching.
    public func times(duration: TimeInterval) -> [TimeInterval] {
        guard duration.isFinite, duration > 0 else { return [] }
        let count = Int((duration / interval).rounded(.up))
        return (0..<count).map { Double($0) * interval }
    }
}
