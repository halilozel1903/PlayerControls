import CoreGraphics
import Foundation

/// The direction of one scrub step: a D-pad press, a click on the edge of the Siri Remote's
/// clickpad, or a ±10 s button.
public enum ScrubDirection: Sendable, Hashable {
    case backward
    case forward

    /// `-1` for backward, `1` for forward.
    public var sign: Double {
        switch self {
        case .backward: return -1
        case .forward: return 1
        }
    }
}

/// Pure timeline arithmetic shared by the model and the views. Every function accepts any input
/// (negative, NaN, a zero duration) and returns something safe to draw.
public enum TimelineMath {
    /// `time` limited to `0...duration`. Non-finite input becomes `0`.
    public static func clamp(_ time: TimeInterval, duration: TimeInterval) -> TimeInterval {
        guard time.isFinite else { return 0 }
        guard duration.isFinite, duration > 0 else { return max(0, time) }
        return min(max(0, time), duration)
    }

    /// How far `time` is through `duration`, from `0` to `1`. A zero or unknown duration gives `0`.
    public static func progress(of time: TimeInterval, duration: TimeInterval) -> Double {
        guard duration.isFinite, duration > 0, time.isFinite else { return 0 }
        return min(max(time / duration, 0), 1)
    }

    /// The time at a `progress` from `0` to `1`.
    public static func time(atProgress progress: Double, duration: TimeInterval) -> TimeInterval {
        guard duration.isFinite, duration > 0, progress.isFinite else { return 0 }
        return min(max(progress, 0), 1) * duration
    }

    /// The time left after `time`, never negative.
    public static func remaining(time: TimeInterval, duration: TimeInterval) -> TimeInterval {
        guard duration.isFinite, duration > 0 else { return 0 }
        return max(0, duration - clamp(time, duration: duration))
    }

    /// The time under a point of a scrubber `width` points wide.
    public static func time(atLocation x: CGFloat, width: CGFloat, duration: TimeInterval) -> TimeInterval {
        guard width > 0 else { return 0 }
        return time(atProgress: Double(x / width), duration: duration)
    }

    // MARK: Swipes and drags

    /// How much slower a drag scrubs when the finger moves away from the bar, like the fine
    /// scrubbing of the system player: full speed on the bar, then half, quarter and a tenth.
    ///
    /// - Parameter verticalOffset: The distance from the bar in points, in either direction.
    public static func fineScrubRate(verticalOffset: CGFloat) -> Double {
        switch abs(verticalOffset) {
        case ..<60: return 1
        case ..<120: return 0.5
        case ..<180: return 0.25
        default: return 0.1
        }
    }

    /// The time change for a horizontal swipe or drag of `translation` points across a scrubber
    /// `width` points wide: the full width covers the full duration at `rate` 1.
    public static func swipeDelta(
        translation: CGFloat,
        width: CGFloat,
        duration: TimeInterval,
        rate: Double = 1
    ) -> TimeInterval {
        guard width > 0, duration.isFinite, duration > 0, translation.isFinite else { return 0 }
        return Double(translation / width) * duration * rate
    }

    /// The scrub time after a swipe or drag that started at `startTime`, clamped to the duration.
    public static func scrubTime(
        from startTime: TimeInterval,
        translation: CGFloat,
        verticalOffset: CGFloat = 0,
        width: CGFloat,
        duration: TimeInterval
    ) -> TimeInterval {
        let rate = fineScrubRate(verticalOffset: verticalOffset)
        let delta = swipeDelta(translation: translation, width: width, duration: duration, rate: rate)
        return clamp(startTime + delta, duration: duration)
    }

    /// How many seconds `points` cover on a scrubber `width` points wide. Used to turn a snap
    /// distance in points into a tolerance in seconds.
    public static func seconds(forPoints points: CGFloat, width: CGFloat, duration: TimeInterval) -> TimeInterval {
        guard width > 0, duration.isFinite, duration > 0 else { return 0 }
        return Double(points / width) * duration
    }

    // MARK: Layout

    /// The leading offset of a preview bubble `bubbleWidth` wide centered over `progress`, kept
    /// inside a scrubber `width` wide.
    public static func bubbleOffset(progress: Double, width: CGFloat, bubbleWidth: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        let center = CGFloat(min(max(progress.isFinite ? progress : 0, 0), 1)) * width
        let maximum = max(0, width - bubbleWidth)
        return min(max(center - bubbleWidth / 2, 0), maximum)
    }
}

/// Scrub step sizes for the D-pad and the edges of the Siri Remote's clickpad.
///
/// A single press moves by the base step (10 s for anything longer than about 17 minutes).
/// Pressing again quickly in the same direction accelerates: 10, 10, 20, 30, 60 seconds, so a
/// long film can be crossed in a few seconds while a single press stays precise.
///
/// ```swift
/// var stepper = ScrubStepper()
/// let first = stepper.step(.forward, duration: 3_134, at: 0)     // 10
/// let second = stepper.step(.forward, duration: 3_134, at: 0.3)  // 10
/// let third = stepper.step(.forward, duration: 3_134, at: 0.6)   // 20
/// ```
public struct ScrubStepper: Sendable, Hashable {
    /// Multipliers of the base step for consecutive quick presses. The last one repeats.
    public var acceleration: [Double]
    /// Presses closer together than this count as a repeat.
    public var repeatInterval: TimeInterval

    private var repeatCount = 0
    private var lastDirection: ScrubDirection?
    private var lastPress: TimeInterval?

    public init(acceleration: [Double] = [1, 1, 2, 3, 6], repeatInterval: TimeInterval = 0.6) {
        self.acceleration = acceleration.isEmpty ? [1] : acceleration
        self.repeatInterval = repeatInterval
    }

    /// The step for one press without acceleration: a hundredth of the duration, between 1 and
    /// 10 seconds, so a 30-second clip still scrubs in small steps.
    public static func baseStep(forDuration duration: TimeInterval) -> TimeInterval {
        guard duration.isFinite, duration > 0 else { return 10 }
        return min(10, max(1, (duration / 100).rounded()))
    }

    /// Registers a press and returns the signed time change for it.
    ///
    /// - Parameters:
    ///   - direction: The direction pressed.
    ///   - duration: The content's duration, which sets the base step.
    ///   - now: A monotonic timestamp in seconds, such as `ProcessInfo.processInfo.systemUptime`.
    public mutating func step(_ direction: ScrubDirection, duration: TimeInterval, at now: TimeInterval) -> TimeInterval {
        if let lastPress, lastDirection == direction, now - lastPress <= repeatInterval, now >= lastPress {
            repeatCount += 1
        } else {
            repeatCount = 0
        }
        lastDirection = direction
        lastPress = now
        let multiplier = acceleration[min(repeatCount, acceleration.count - 1)]
        return direction.sign * Self.baseStep(forDuration: duration) * multiplier
    }

    /// Forgets earlier presses, so the next one is a single step again.
    public mutating func reset() {
        repeatCount = 0
        lastDirection = nil
        lastPress = nil
    }
}
