@preconcurrency import AVFoundation
import Foundation
import Observation

/// The state behind the controls: playback from a `PlaybackEngine`, plus scrubbing, the skip
/// button, track menu and auto-hide timer.
///
/// ```swift
/// // A real player:
/// let model = PlayerModel(player: AVPlayer(url: url), title: "Northern Signal", chapters: chapters)
///
/// // No video at all, for previews and tests:
/// let preview = PlayerModel(
///     engine: PreviewPlaybackEngine(duration: 3_134, position: 1_421, isPlaying: true),
///     title: "Northern Signal"
/// )
/// ```
@MainActor
@Observable
public final class PlayerModel {
    // MARK: Content

    /// The title in the top-left corner.
    public var title: String
    /// A second line under the title, such as "S1 · E3 · Northern Signal".
    public var subtitle: String?
    /// Chapters, in any order.
    public var chapters: [Chapter] {
        get { orderedChapters }
        set { orderedChapters = newValue.sortedByStart }
    }
    /// Intro, recap and credits windows.
    public var skipWindows: [SkipWindow]
    /// Auto-hide delay, skip interval and snapping.
    public var configuration: PlayerControlsConfiguration

    // MARK: State

    /// The engine's latest state.
    public private(set) var snapshot: PlaybackSnapshot
    /// Whether the controls overlay is on screen.
    public private(set) var controlsVisible = true
    /// The position being previewed while scrubbing, or `nil` when not scrubbing.
    public private(set) var scrubTime: TimeInterval? = nil
    /// The thumbnail for the scrub position, once loaded.
    public private(set) var scrubThumbnail: Thumbnail? = nil
    /// Whether the subtitles and audio panel is open.
    public private(set) var isTrackPanelPresented = false

    /// The engine that plays the video.
    public let engine: any PlaybackEngine
    /// Where scrubbing thumbnails come from; `nil` shows the time only.
    public let thumbnails: (any ThumbnailProvider)?

    private var orderedChapters: [Chapter]
    @ObservationIgnored private var stepper = ScrubStepper()
    @ObservationIgnored private var hideTask: Task<Void, Never>? = nil
    @ObservationIgnored private var thumbnailTask: Task<Void, Never>? = nil
    @ObservationIgnored private var requestedThumbnailKey: TimeInterval? = nil
    @ObservationIgnored private var thumbnailTimeline = ThumbnailTimeline(interval: 10)
    @ObservationIgnored private var resumesAfterScrub = false

    /// - Parameters:
    ///   - engine: The player to control.
    ///   - title: The title shown at the top.
    ///   - subtitle: A second line, such as the episode.
    ///   - chapters: Chapters for tick marks, the chapter label and snapping.
    ///   - skipWindows: Intro, recap and credits windows.
    ///   - thumbnails: Scrubbing thumbnails.
    ///   - thumbnailInterval: Seconds between thumbnails, which sets how often a new one is requested.
    ///   - configuration: Auto-hide delay, skip interval and snapping.
    public init(
        engine: any PlaybackEngine,
        title: String,
        subtitle: String? = nil,
        chapters: [Chapter] = [],
        skipWindows: [SkipWindow] = [],
        thumbnails: (any ThumbnailProvider)? = nil,
        thumbnailInterval: TimeInterval = 10,
        configuration: PlayerControlsConfiguration = .standard
    ) {
        self.engine = engine
        self.title = title
        self.subtitle = subtitle
        orderedChapters = chapters.sortedByStart
        self.skipWindows = skipWindows
        self.thumbnails = thumbnails
        thumbnailTimeline = ThumbnailTimeline(interval: thumbnailInterval)
        self.configuration = configuration
        snapshot = engine.snapshot
        engine.onUpdate = { [weak self] snapshot in
            self?.apply(snapshot)
        }
        scheduleAutoHide()
    }

    /// Controls for an `AVPlayer`. Thumbnails come from the current item's asset unless you pass
    /// a provider or turn them off with `generatesThumbnails: false`.
    public convenience init(
        player: AVPlayer,
        title: String,
        subtitle: String? = nil,
        chapters: [Chapter] = [],
        skipWindows: [SkipWindow] = [],
        thumbnails: (any ThumbnailProvider)? = nil,
        generatesThumbnails: Bool = true,
        configuration: PlayerControlsConfiguration = .standard
    ) {
        var provider = thumbnails
        if provider == nil, generatesThumbnails, let asset = player.currentItem?.asset {
            provider = AssetThumbnailProvider(asset: asset)
        }
        self.init(
            engine: AVPlayerPlaybackEngine(player: player),
            title: title,
            subtitle: subtitle,
            chapters: chapters,
            skipWindows: skipWindows,
            thumbnails: provider,
            configuration: configuration
        )
    }

    /// The `AVPlayer` behind an `AVPlayerPlaybackEngine`, for the video surface.
    public var avPlayer: AVPlayer? {
        (engine as? AVPlayerPlaybackEngine)?.player
    }

    // MARK: Derived values

    /// The duration in seconds; `0` while unknown.
    public var duration: TimeInterval { snapshot.duration }
    /// Whether playback runs (or waits for data to run).
    public var isPlaying: Bool { snapshot.isPlaying }
    /// Whether the player waits for data.
    public var isBuffering: Bool { snapshot.isBuffering }
    /// Whether the viewer is scrubbing.
    public var isScrubbing: Bool { scrubTime != nil }
    /// The playback position.
    public var playbackTime: TimeInterval { snapshot.currentTime }
    /// The time the controls show: the scrub position while scrubbing, otherwise playback.
    public var displayTime: TimeInterval { scrubTime ?? snapshot.currentTime }
    /// `displayTime` as a fraction of the duration.
    public var progress: Double { TimelineMath.progress(of: displayTime, duration: duration) }
    /// The playback position as a fraction of the duration, even while scrubbing.
    public var playbackProgress: Double { TimelineMath.progress(of: playbackTime, duration: duration) }
    /// "23:41" or "1:02:03".
    public var elapsedText: String { PlaybackTimeFormatter.string(from: displayTime, reference: duration) }
    /// "-28:33".
    public var remainingText: String { PlaybackTimeFormatter.remainingString(time: displayTime, duration: duration) }
    /// The chapter at the displayed time.
    public var currentChapter: Chapter? { orderedChapters.chapter(at: displayTime) }
    /// Chapter boundaries from `0` to `1`, when ticks are enabled.
    public var chapterTicks: [Double] {
        configuration.showsChapterTicks ? orderedChapters.tickProgress(duration: duration) : []
    }
    /// Buffered ranges from `0` to `1`.
    public var bufferedSegments: [ClosedRange<Double>] {
        BufferMath.segments(snapshot.bufferedRanges, duration: duration)
    }
    /// The skip window whose button is on screen now.
    public var visibleSkipWindow: SkipWindow? {
        skipWindows.visibleWindow(at: snapshot.currentTime, isScrubbing: isScrubbing)
    }
    /// The subtitle and audio tracks.
    public var tracks: TrackSelection { snapshot.tracks }
    /// Whether the subtitles and audio button is shown.
    public var showsTrackButton: Bool { configuration.showsTrackMenu && !tracks.isEmpty }

    // MARK: Playback

    public func play() {
        engine.play()
        registerInteraction()
    }

    public func pause() {
        engine.pause()
        registerInteraction()
    }

    public func togglePlayPause() {
        isPlaying ? pause() : play()
    }

    /// Seeks to `time`, ending any scrub.
    public func seek(to time: TimeInterval) {
        cancelScrubState()
        engine.seek(to: TimelineMath.clamp(time, duration: duration))
        registerInteraction()
    }

    /// Jumps back by the configured skip interval.
    public func skipBackward() {
        seek(to: playbackTime - configuration.skipInterval)
    }

    /// Jumps forward by the configured skip interval.
    public func skipForward() {
        seek(to: playbackTime + configuration.skipInterval)
    }

    /// Seeks to the end of the visible skip window ("Skip Intro").
    public func skipVisibleWindow() {
        guard let window = visibleSkipWindow else { return }
        seek(to: window.end)
    }

    /// Seeks to the next chapter's start.
    public func nextChapter() {
        guard let start = orderedChapters.nextStart(after: playbackTime) else { return }
        seek(to: start)
    }

    /// Seeks to the current chapter's start, or the previous chapter near a start.
    public func previousChapter() {
        guard let start = orderedChapters.previousStart(before: playbackTime) else { return }
        seek(to: start)
    }

    // MARK: Scrubbing

    /// Starts scrubbing at the playback position. Playback pauses and resumes on commit if it was
    /// running.
    public func beginScrubbing() {
        guard scrubTime == nil else { return }
        let wasPlaying = isPlaying
        resumesAfterScrub = wasPlaying
        stepper.reset()
        scrubTime = playbackTime
        if wasPlaying {
            engine.pause()
        }
        controlsVisible = true
        isTrackPanelPresented = false
        hideTask?.cancel()
        loadThumbnail()
    }

    /// Moves the scrub position to `time`, starting a scrub if needed.
    ///
    /// - Parameter snapTolerance: Seconds within which the position snaps to a chapter start.
    ///   `nil` uses `configuration.chapterSnapTolerance`; `0` turns snapping off for this move.
    public func scrub(to time: TimeInterval, snapTolerance: TimeInterval? = nil) {
        if scrubTime == nil {
            beginScrubbing()
        }
        var target = TimelineMath.clamp(time, duration: duration)
        if configuration.snapsToChapters {
            target = orderedChapters.snap(target, tolerance: snapTolerance ?? configuration.chapterSnapTolerance)
        }
        scrubTime = target
        loadThumbnail()
    }

    /// One D-pad press or click on the edge of the Siri Remote's clickpad. Quick repeated
    /// presses accelerate (see `ScrubStepper`).
    ///
    /// - Parameter now: A monotonic timestamp; defaults to the system uptime.
    public func step(_ direction: ScrubDirection, at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if scrubTime == nil {
            beginScrubbing()
        }
        let delta = stepper.step(direction, duration: duration, at: now)
        scrub(to: (scrubTime ?? playbackTime) + delta)
    }

    /// Seeks to the scrub position and resumes playback if it ran before.
    public func commitScrub() {
        guard let target = scrubTime else { return }
        let resume = resumesAfterScrub
        cancelScrubState()
        engine.seek(to: target)
        if resume {
            engine.play()
        }
        registerInteraction()
    }

    /// Leaves the scrub without seeking and resumes playback if it ran before.
    public func cancelScrub() {
        guard scrubTime != nil else { return }
        let resume = resumesAfterScrub
        cancelScrubState()
        if resume {
            engine.play()
        }
        registerInteraction()
    }

    private func cancelScrubState() {
        scrubTime = nil
        scrubThumbnail = nil
        requestedThumbnailKey = nil
        thumbnailTask?.cancel()
        thumbnailTask = nil
        resumesAfterScrub = false
        stepper.reset()
    }

    private func loadThumbnail() {
        guard let thumbnails, let time = scrubTime else { return }
        let key = thumbnailTimeline.key(for: time, duration: duration)
        guard key != requestedThumbnailKey else { return }
        requestedThumbnailKey = key
        thumbnailTask?.cancel()
        thumbnailTask = Task { [weak self] in
            let thumbnail = await thumbnails.thumbnail(at: key)
            guard !Task.isCancelled, let self, self.requestedThumbnailKey == key else { return }
            self.scrubThumbnail = thumbnail
        }
    }

    // MARK: Tracks

    public func selectSubtitle(_ id: MediaTrack.ID?) {
        engine.selectSubtitle(id)
        registerInteraction()
    }

    public func selectAudio(_ id: MediaTrack.ID) {
        engine.selectAudio(id)
        registerInteraction()
    }

    /// Opens the subtitles and audio panel. The controls stay up while it is open.
    public func presentTrackPanel() {
        cancelScrub()
        controlsVisible = true
        isTrackPanelPresented = true
        hideTask?.cancel()
    }

    public func dismissTrackPanel() {
        isTrackPanelPresented = false
        registerInteraction()
    }

    // MARK: Visibility

    /// Shows the controls and restarts the auto-hide timer.
    public func showControls() {
        controlsVisible = true
        scheduleAutoHide()
    }

    /// Hides the controls now. Ignored while scrubbing or while the track panel is open.
    public func hideControls() {
        guard !isScrubbing, !isTrackPanelPresented else { return }
        hideTask?.cancel()
        controlsVisible = false
    }

    public func toggleControls() {
        controlsVisible ? hideControls() : showControls()
    }

    /// Call on any interaction (a button, a swipe) to keep the controls up a little longer.
    public func registerInteraction() {
        if controlsVisible {
            scheduleAutoHide()
        }
    }

    private func scheduleAutoHide() {
        hideTask?.cancel()
        hideTask = nil
        guard let delay = configuration.autoHideDelay, controlsVisible, isPlaying, !isScrubbing, !isTrackPanelPresented else {
            return
        }
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            self.hideControls()
        }
    }

    private func apply(_ snapshot: PlaybackSnapshot) {
        let wasPlaying = self.snapshot.isPlaying
        self.snapshot = snapshot
        if wasPlaying != snapshot.isPlaying {
            if snapshot.isPlaying {
                scheduleAutoHide()
            } else if !isScrubbing {
                // Paused: keep the controls up, like every system player.
                hideTask?.cancel()
                controlsVisible = true
            }
        }
    }
}

extension PlayerModel: Identifiable {
    /// The model's identity, so it can drive `fullScreenCover(item:)` and `sheet(item:)`.
    /// `nonisolated` because `Identifiable` is not tied to the main actor.
    public nonisolated var id: ObjectIdentifier {
        ObjectIdentifier(self)
    }
}
