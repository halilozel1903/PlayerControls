import Foundation

/// Everything the controls draw from the player, captured at one moment.
public struct PlaybackSnapshot: Hashable, Sendable {
    /// The playback position in seconds.
    public var currentTime: TimeInterval
    /// The duration in seconds; `0` while unknown.
    public var duration: TimeInterval
    /// Whether playback is running or waiting to run (buffering counts as playing).
    public var isPlaying: Bool
    /// Whether the player waits for data.
    public var isBuffering: Bool
    /// The loaded ranges of the current item.
    public var bufferedRanges: [TimeRange]
    /// The subtitle and audio tracks.
    public var tracks: TrackSelection

    public init(
        currentTime: TimeInterval = 0,
        duration: TimeInterval = 0,
        isPlaying: Bool = false,
        isBuffering: Bool = false,
        bufferedRanges: [TimeRange] = [],
        tracks: TrackSelection = TrackSelection()
    ) {
        self.currentTime = currentTime
        self.duration = duration
        self.isPlaying = isPlaying
        self.isBuffering = isBuffering
        self.bufferedRanges = bufferedRanges
        self.tracks = tracks
    }
}

/// The small surface of a player that `PlayerModel` needs.
///
/// `AVPlayerPlaybackEngine` drives a real `AVPlayer`; `PreviewPlaybackEngine` has a fixed
/// duration and position so previews, screenshots and tests need no video. Conform your own type
/// to drive the controls from another player.
@MainActor
public protocol PlaybackEngine: AnyObject {
    /// The current state.
    var snapshot: PlaybackSnapshot { get }
    /// Called on the main actor whenever the snapshot changes. `PlayerModel` sets it.
    var onUpdate: ((PlaybackSnapshot) -> Void)? { get set }

    func play()
    func pause()
    /// Seeks precisely to `time` in seconds.
    func seek(to time: TimeInterval)
    /// Selects a subtitle track, or turns subtitles off with `nil`.
    func selectSubtitle(_ id: MediaTrack.ID?)
    /// Selects an audio track.
    func selectAudio(_ id: MediaTrack.ID)
}
