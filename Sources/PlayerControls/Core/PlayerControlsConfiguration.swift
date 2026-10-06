import Foundation

/// Behavior of the controls overlay.
public struct PlayerControlsConfiguration: Hashable, Sendable {
    /// Seconds without interaction after which the controls hide while playing. `nil` keeps them
    /// on screen (useful for screenshots and previews).
    public var autoHideDelay: TimeInterval?
    /// The jump of the back and forward buttons, in seconds.
    public var skipInterval: TimeInterval
    /// Whether scrubbing near a chapter start lands on it.
    public var snapsToChapters: Bool
    /// How close, in seconds, a D-pad scrub has to come to a chapter start to snap to it. Drags
    /// on iOS use a distance in points instead (see `dragSnapDistance`).
    public var chapterSnapTolerance: TimeInterval
    /// How close, in points, a drag has to come to a chapter tick to snap to it.
    public var dragSnapDistance: Double
    /// Whether the scrubber shows chapter boundaries.
    public var showsChapterTicks: Bool
    /// Whether the subtitles and audio button is shown when the item has tracks to choose from.
    public var showsTrackMenu: Bool

    public init(
        autoHideDelay: TimeInterval? = 5,
        skipInterval: TimeInterval = 10,
        snapsToChapters: Bool = true,
        chapterSnapTolerance: TimeInterval = 4,
        dragSnapDistance: Double = 10,
        showsChapterTicks: Bool = true,
        showsTrackMenu: Bool = true
    ) {
        self.autoHideDelay = autoHideDelay
        self.skipInterval = max(1, skipInterval)
        self.snapsToChapters = snapsToChapters
        self.chapterSnapTolerance = max(0, chapterSnapTolerance)
        self.dragSnapDistance = max(0, dragSnapDistance)
        self.showsChapterTicks = showsChapterTicks
        self.showsTrackMenu = showsTrackMenu
    }

    /// The default behavior: hide after 5 seconds, ±10 s buttons, snapping on.
    public static let standard = PlayerControlsConfiguration()

    /// Controls that never hide, for screenshots, previews and paused demos.
    public static let alwaysVisible = PlayerControlsConfiguration(autoHideDelay: nil)
}

/// The SF Symbol names for the back and forward buttons. Intervals with a numbered symbol
/// (5, 10, 15, 30, 45, 60, 75 and 90 seconds) get it; others use the plain arrow.
public enum SkipSymbol {
    static let numbered: Set<Int> = [5, 10, 15, 30, 45, 60, 75, 90]

    public static func backward(for interval: TimeInterval) -> String {
        name("gobackward", interval: interval)
    }

    public static func forward(for interval: TimeInterval) -> String {
        name("goforward", interval: interval)
    }

    private static func name(_ base: String, interval: TimeInterval) -> String {
        let seconds = Int(interval.rounded())
        guard Double(seconds) == interval, numbered.contains(seconds) else { return base }
        return "\(base).\(seconds)"
    }
}
