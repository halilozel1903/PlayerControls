import Foundation

/// A named section of a video, starting at `start` and running until the next chapter.
///
/// ```swift
/// let chapters = [
///     Chapter(title: "Previously", start: 0),
///     Chapter(title: "The Station", start: 115),
///     Chapter(title: "Whiteout", start: 680),
/// ]
/// chapters.chapter(at: 300)?.title   // "The Station"
/// ```
public struct Chapter: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    /// The start time in seconds.
    public var start: TimeInterval

    /// - Parameter id: A stable identifier. Defaults to the start time and title.
    public init(id: String? = nil, title: String, start: TimeInterval) {
        self.id = id ?? "\(start)-\(title)"
        self.title = title
        self.start = start
    }
}

extension Array where Element == Chapter {
    /// The chapters ordered by start time.
    public var sortedByStart: [Chapter] {
        sorted { $0.start < $1.start }
    }

    /// The index of the chapter playing at `time` in the array sorted by start, or `nil` before
    /// the first chapter.
    public func index(at time: TimeInterval) -> Int? {
        let sorted = sortedByStart
        return sorted.lastIndex { $0.start <= time }
    }

    /// The chapter playing at `time`, or `nil` before the first chapter.
    public func chapter(at time: TimeInterval) -> Chapter? {
        let sorted = sortedByStart
        return sorted.last { $0.start <= time }
    }

    /// The end of `chapter`: the next chapter's start, or `duration` for the last one.
    public func end(of chapter: Chapter, duration: TimeInterval) -> TimeInterval {
        sortedByStart.first { $0.start > chapter.start }?.start ?? duration
    }

    /// The start of the first chapter after `time`, or `nil` in the last chapter.
    public func nextStart(after time: TimeInterval) -> TimeInterval? {
        sortedByStart.first { $0.start > time }?.start
    }

    /// Where a "previous chapter" command goes: the start of the current chapter when more than
    /// `threshold` seconds have played in it, otherwise the start of the chapter before.
    public func previousStart(before time: TimeInterval, threshold: TimeInterval = 3) -> TimeInterval? {
        let sorted = sortedByStart
        guard let current = sorted.lastIndex(where: { $0.start <= time }) else { return nil }
        if time - sorted[current].start > threshold || current == 0 {
            return sorted[current].start
        }
        return sorted[current - 1].start
    }

    /// `time` moved onto the nearest chapter start within `tolerance` seconds, or unchanged when
    /// no chapter starts that close. The start of the first chapter at `0` is not a snap target,
    /// so scrubbing near the beginning stays precise.
    public func snap(_ time: TimeInterval, tolerance: TimeInterval) -> TimeInterval {
        guard tolerance > 0 else { return time }
        var best: TimeInterval?
        for chapter in self where chapter.start > 0 {
            let distance = abs(chapter.start - time)
            guard distance <= tolerance else { continue }
            if let current = best, abs(current - time) <= distance { continue }
            best = chapter.start
        }
        return best ?? time
    }

    /// The positions of chapter boundaries on a scrubber, from `0` to `1`, without the start of
    /// the timeline itself and anything at or past the end.
    public func tickProgress(duration: TimeInterval) -> [Double] {
        guard duration.isFinite, duration > 0 else { return [] }
        return sortedByStart
            .map(\.start)
            .filter { $0 > 0 && $0 < duration }
            .map { $0 / duration }
    }
}
