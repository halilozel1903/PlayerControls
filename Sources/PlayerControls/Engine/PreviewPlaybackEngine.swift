import Foundation

/// A playback engine without video: a fixed duration and position you set, and tracks you pass
/// in. Use it for SwiftUI previews, screenshots and tests.
///
/// By default time stands still even while "playing", so every render is identical. Set
/// `simulatesPlayback` to let a preview tick along in real time.
///
/// ```swift
/// let engine = PreviewPlaybackEngine(duration: 3_134, position: 1_421, isPlaying: true)
/// let model = PlayerModel(engine: engine, title: "Northern Signal")
/// ```
@MainActor
public final class PreviewPlaybackEngine: PlaybackEngine {
    public private(set) var snapshot: PlaybackSnapshot {
        didSet {
            if snapshot != oldValue { onUpdate?(snapshot) }
        }
    }

    public var onUpdate: ((PlaybackSnapshot) -> Void)?

    /// Seconds loaded ahead of the position, drawn as the buffered track.
    public var bufferedAhead: TimeInterval {
        didSet { refreshBuffer() }
    }

    /// Advances the position in real time while playing.
    public var simulatesPlayback: Bool {
        didSet { updateClock() }
    }

    /// Every seek, in order. Handy in tests.
    public private(set) var seeks: [TimeInterval] = []

    private var clock: Task<Void, Never>?

    public init(
        duration: TimeInterval,
        position: TimeInterval = 0,
        isPlaying: Bool = false,
        bufferedAhead: TimeInterval = 90,
        tracks: TrackSelection = PreviewPlaybackEngine.sampleTracks,
        simulatesPlayback: Bool = false
    ) {
        self.bufferedAhead = bufferedAhead
        self.simulatesPlayback = simulatesPlayback
        snapshot = PlaybackSnapshot(
            currentTime: TimelineMath.clamp(position, duration: duration),
            duration: max(0, duration),
            isPlaying: isPlaying,
            bufferedRanges: [],
            tracks: tracks
        )
        refreshBuffer()
        updateClock()
    }

    public func play() {
        if snapshot.currentTime >= snapshot.duration {
            snapshot.currentTime = 0
        }
        snapshot.isPlaying = true
        updateClock()
    }

    public func pause() {
        snapshot.isPlaying = false
        updateClock()
    }

    public func seek(to time: TimeInterval) {
        let target = TimelineMath.clamp(time, duration: snapshot.duration)
        seeks.append(target)
        snapshot.currentTime = target
        refreshBuffer()
    }

    public func selectSubtitle(_ id: MediaTrack.ID?) {
        snapshot.tracks.selectSubtitle(id)
    }

    public func selectAudio(_ id: MediaTrack.ID) {
        snapshot.tracks.selectAudio(id)
    }

    /// Moves the position forward by `seconds` as if playback ran; stops at the end.
    public func advance(by seconds: TimeInterval) {
        let target = TimelineMath.clamp(snapshot.currentTime + seconds, duration: snapshot.duration)
        snapshot.currentTime = target
        if target >= snapshot.duration {
            snapshot.isPlaying = false
            updateClock()
        }
        refreshBuffer()
    }

    /// Sets the buffering flag, to preview a spinner state.
    public func setBuffering(_ isBuffering: Bool) {
        snapshot.isBuffering = isBuffering
    }

    private func refreshBuffer() {
        let start = snapshot.currentTime
        let end = TimelineMath.clamp(start + bufferedAhead, duration: snapshot.duration)
        snapshot.bufferedRanges = end > start ? [TimeRange(start: start, end: end)] : []
    }

    private func updateClock() {
        guard simulatesPlayback, snapshot.isPlaying else {
            clock?.cancel()
            clock = nil
            return
        }
        guard clock == nil else { return }
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, !Task.isCancelled else { return }
                self.advance(by: 0.25)
            }
        }
    }

    /// Five subtitle languages (one with SDH) and three audio tracks, English selected.
    public nonisolated static let sampleTracks = TrackSelection(
        subtitles: [
            MediaTrack(id: "sub-en", kind: .subtitle, displayName: "English", languageCode: "en"),
            MediaTrack(id: "sub-en-sdh", kind: .subtitle, displayName: "English", languageCode: "en", detail: "SDH"),
            MediaTrack(id: "sub-es", kind: .subtitle, displayName: "Español", languageCode: "es"),
            MediaTrack(id: "sub-fr", kind: .subtitle, displayName: "Français", languageCode: "fr"),
            MediaTrack(id: "sub-ja", kind: .subtitle, displayName: "日本語", languageCode: "ja"),
        ],
        audio: [
            MediaTrack(id: "audio-en", kind: .audio, displayName: "English", languageCode: "en", detail: "5.1"),
            MediaTrack(id: "audio-es", kind: .audio, displayName: "Español", languageCode: "es"),
            MediaTrack(id: "audio-en-ad", kind: .audio, displayName: "English", languageCode: "en", detail: "Audio Description"),
        ],
        selectedSubtitleID: nil,
        selectedAudioID: "audio-en"
    )
}
