import Foundation

/// A stretch of the video the viewer can jump over: an intro, a recap or the end credits.
///
/// While playback is inside the window the controls show a button ("Skip Intro") that seeks to
/// `end`.
///
/// ```swift
/// let intro = SkipWindow(kind: .intro, start: 45, end: 115)
/// intro.isButtonVisible(at: 60, isScrubbing: false)   // true
/// ```
public struct SkipWindow: Identifiable, Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        case intro
        case recap
        case credits

        /// The default button title.
        public var defaultTitle: String {
            switch self {
            case .intro: return "Skip Intro"
            case .recap: return "Skip Recap"
            case .credits: return "Skip Credits"
            }
        }
    }

    public var kind: Kind
    /// Where the window starts, in seconds.
    public var start: TimeInterval
    /// Where the window ends and where the button seeks to, in seconds.
    public var end: TimeInterval
    /// The button title.
    public var title: String

    public var id: String { "\(kind.rawValue)-\(start)-\(end)" }

    /// - Parameter title: Defaults to "Skip Intro", "Skip Recap" or "Skip Credits".
    public init(kind: Kind, start: TimeInterval, end: TimeInterval, title: String? = nil) {
        self.kind = kind
        self.start = min(start, end)
        self.end = max(start, end)
        self.title = title ?? kind.defaultTitle
    }

    /// Whether `time` is inside the window. The end is excluded, so after skipping the button
    /// is gone.
    public func contains(_ time: TimeInterval) -> Bool {
        time >= start && time < end
    }

    /// Whether the skip button should be on screen at `time`.
    ///
    /// The button hides while the viewer scrubs (the preview bubble is the focus then) and in the
    /// last `minimumRemaining` seconds of the window, where skipping would only flash on screen.
    public func isButtonVisible(at time: TimeInterval, isScrubbing: Bool, minimumRemaining: TimeInterval = 1) -> Bool {
        guard !isScrubbing, contains(time) else { return false }
        return end - time > minimumRemaining
    }
}

extension Array where Element == SkipWindow {
    /// The window whose button should show at `time`, the earliest-starting one when windows
    /// overlap.
    public func visibleWindow(at time: TimeInterval, isScrubbing: Bool) -> SkipWindow? {
        self
            .filter { $0.isButtonVisible(at: time, isScrubbing: isScrubbing) }
            .min { $0.start < $1.start }
    }
}
