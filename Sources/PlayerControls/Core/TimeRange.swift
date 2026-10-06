import Foundation

/// A range of media time in seconds, such as a buffered (loaded) range of a stream.
public struct TimeRange: Hashable, Sendable {
    public var start: TimeInterval
    public var end: TimeInterval

    public init(start: TimeInterval, end: TimeInterval) {
        self.start = min(start, end)
        self.end = max(start, end)
    }

    public var duration: TimeInterval { end - start }

    /// Whether `time` lies in the range, both ends included.
    public func contains(_ time: TimeInterval) -> Bool {
        time >= start && time <= end
    }
}

/// Buffered range arithmetic for the scrubber's "loaded" track.
public enum BufferMath {
    /// The ranges sorted, with overlapping ranges and ranges less than `gap` seconds apart joined.
    /// Empty and non-finite ranges are dropped.
    public static func merged(_ ranges: [TimeRange], gap: TimeInterval = 0.5) -> [TimeRange] {
        let valid = ranges
            .filter { $0.start.isFinite && $0.end.isFinite && $0.duration > 0 }
            .sorted { $0.start < $1.start }
        var result: [TimeRange] = []
        for range in valid {
            if let last = result.last, range.start <= last.end + gap {
                result[result.count - 1] = TimeRange(start: last.start, end: max(last.end, range.end))
            } else {
                result.append(range)
            }
        }
        return result
    }

    /// How many seconds are loaded ahead of `time` without a gap; `0` when `time` is not buffered.
    public static func bufferedAhead(of time: TimeInterval, in ranges: [TimeRange]) -> TimeInterval {
        guard let range = merged(ranges).first(where: { $0.contains(time) }) else { return 0 }
        return range.end - time
    }

    /// The buffered ranges as fractions of `duration`, clamped to `0...1`, ready to draw.
    public static func segments(_ ranges: [TimeRange], duration: TimeInterval) -> [ClosedRange<Double>] {
        guard duration.isFinite, duration > 0 else { return [] }
        return merged(ranges).compactMap { range in
            let lower = TimelineMath.progress(of: range.start, duration: duration)
            let upper = TimelineMath.progress(of: range.end, duration: duration)
            return upper > lower ? lower...upper : nil
        }
    }
}
