import Foundation

/// Formats playback times the way video players show them: `m:ss` for short content and
/// `h:mm:ss` once the content (or the time itself) reaches an hour.
///
/// ```swift
/// PlaybackTimeFormatter.string(from: 83)                       // "1:23"
/// PlaybackTimeFormatter.string(from: 83, reference: 5_400)     // "0:01:23"
/// PlaybackTimeFormatter.remainingString(time: 600, duration: 3_134) // "-42:14"
/// ```
public enum PlaybackTimeFormatter {
    /// Formats `seconds` as `m:ss` or `h:mm:ss`.
    ///
    /// - Parameters:
    ///   - seconds: The time to format. Negative values are treated as zero, fractions are dropped.
    ///   - reference: Usually the duration. When it is an hour or longer every time gets an hour
    ///     field, so the labels on both ends of a scrubber line up.
    /// - Returns: The formatted time, or `"--:--"` for a time that is not finite.
    public static func string(from seconds: TimeInterval, reference: TimeInterval? = nil) -> String {
        guard seconds.isFinite else { return "--:--" }
        let total = Int(max(0, seconds).rounded(.down))
        return format(totalSeconds: total, showsHours: total >= 3_600 || (reference ?? 0) >= 3_600)
    }

    /// The time left, with a leading minus sign: `"-42:14"`.
    ///
    /// The remaining time is rounded up, so the label reaches `-0:00` only at the very end.
    public static func remainingString(time: TimeInterval, duration: TimeInterval) -> String {
        guard time.isFinite, duration.isFinite, duration > 0 else { return "--:--" }
        let remaining = TimelineMath.remaining(time: time, duration: duration)
        let total = Int(remaining.rounded(.up))
        return "-" + format(totalSeconds: total, showsHours: duration >= 3_600)
    }

    /// A spoken form for VoiceOver, for example "23 minutes, 41 seconds".
    public static func accessibilityString(from seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "" }
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .full
        formatter.zeroFormattingBehavior = .dropAll
        let total = max(0, seconds).rounded(.down)
        if total == 0 {
            formatter.zeroFormattingBehavior = .dropLeading
            formatter.allowedUnits = [.second]
        }
        return formatter.string(from: total) ?? ""
    }

    private static func format(totalSeconds total: Int, showsHours: Bool) -> String {
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        if showsHours {
            return "\(hours):\(twoDigits(minutes)):\(twoDigits(seconds))"
        }
        return "\(minutes):\(twoDigits(seconds))"
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}
