@preconcurrency import AVFoundation
import Foundation

/// A playback engine backed by `AVPlayer`.
///
/// It samples the position with a periodic time observer (removed again when the engine goes
/// away), watches `timeControlStatus` and the current item, and reads the subtitle and audio
/// tracks from the asset's legible and audible `AVMediaSelectionGroup`s. All callbacks hop to
/// the main actor before they touch any state.
@MainActor
public final class AVPlayerPlaybackEngine: PlaybackEngine {
    /// The player being controlled.
    public let player: AVPlayer

    public private(set) var snapshot = PlaybackSnapshot()
    public var onUpdate: ((PlaybackSnapshot) -> Void)?

    private var timeObservation: PeriodicTimeObservation?
    private var statusObservation: NSKeyValueObservation?
    private var itemObservation: NSKeyValueObservation?
    private var trackTask: Task<Void, Never>?
    private var legibleGroup: AVMediaSelectionGroup?
    private var audibleGroup: AVMediaSelectionGroup?
    private var legibleOptions: [MediaTrack.ID: AVMediaSelectionOption] = [:]
    private var audibleOptions: [MediaTrack.ID: AVMediaSelectionOption] = [:]
    private var loadedItem: ObjectIdentifier?

    /// - Parameters:
    ///   - player: The player to control. Its current item can change later.
    ///   - updateInterval: How often the position is sampled while playing, in seconds.
    public init(player: AVPlayer, updateInterval: TimeInterval = 0.25) {
        self.player = player
        timeObservation = PeriodicTimeObservation(player: player, interval: updateInterval) { [weak self] in
            self?.refresh()
        }
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { @Sendable [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        itemObservation = player.observe(\.currentItem, options: [.new]) { @Sendable [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.currentItemChanged()
            }
        }
        currentItemChanged()
    }

    /// Stops observing the player. The engine also stops when it is released; call this to stop
    /// earlier, for example when the player is reused elsewhere.
    public func invalidate() {
        timeObservation = nil
        statusObservation?.invalidate()
        statusObservation = nil
        itemObservation?.invalidate()
        itemObservation = nil
        trackTask?.cancel()
        trackTask = nil
    }

    public func play() {
        if snapshot.duration > 0, snapshot.currentTime >= snapshot.duration - 0.5 {
            player.seek(to: .zero)
        }
        player.play()
        snapshot.isPlaying = true
        publish()
    }

    public func pause() {
        player.pause()
        snapshot.isPlaying = false
        publish()
    }

    public func seek(to time: TimeInterval) {
        let target = TimelineMath.clamp(time, duration: snapshot.duration)
        // Show the target right away; the periodic observer reports the real time after the seek.
        snapshot.currentTime = target
        publish()
        player.seek(
            to: CMTime(seconds: target, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    public func selectSubtitle(_ id: MediaTrack.ID?) {
        guard let item = player.currentItem, let group = legibleGroup else { return }
        if let id {
            guard let option = legibleOptions[id] else { return }
            item.select(option, in: group)
        } else {
            item.select(nil, in: group)
        }
        snapshot.tracks.selectSubtitle(id)
        publish()
    }

    public func selectAudio(_ id: MediaTrack.ID) {
        guard let item = player.currentItem, let group = audibleGroup, let option = audibleOptions[id] else { return }
        item.select(option, in: group)
        snapshot.tracks.selectAudio(id)
        publish()
    }

    // MARK: State

    private func refresh() {
        var next = snapshot
        let time = player.currentTime().seconds
        next.currentTime = time.isFinite ? max(0, time) : 0
        if let item = player.currentItem {
            let duration = item.duration.seconds
            next.duration = duration.isFinite ? max(0, duration) : 0
            next.bufferedRanges = item.loadedTimeRanges.map { value in
                let range = value.timeRangeValue
                return TimeRange(start: range.start.seconds, end: range.end.seconds)
            }
        } else {
            next.duration = 0
            next.bufferedRanges = []
        }
        next.isBuffering = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
        next.isPlaying = player.timeControlStatus != .paused
        if next != snapshot {
            snapshot = next
            publish()
        }
    }

    private func publish() {
        onUpdate?(snapshot)
    }

    private func currentItemChanged() {
        let identifier = player.currentItem.map(ObjectIdentifier.init)
        guard identifier != loadedItem else {
            refresh()
            return
        }
        loadedItem = identifier
        legibleGroup = nil
        audibleGroup = nil
        legibleOptions = [:]
        audibleOptions = [:]
        snapshot.tracks = TrackSelection()
        refresh()
        publish()
        loadTracks()
    }

    private func loadTracks() {
        trackTask?.cancel()
        guard let asset = player.currentItem?.asset, let expected = loadedItem else { return }
        trackTask = Task { [weak self] in
            let legible = try? await asset.loadMediaSelectionGroup(for: .legible)
            let audible = try? await asset.loadMediaSelectionGroup(for: .audible)
            guard !Task.isCancelled, let self else { return }
            self.applyGroups(legible: legible, audible: audible, expectedItem: expected)
        }
    }

    private func applyGroups(legible: AVMediaSelectionGroup?, audible: AVMediaSelectionGroup?, expectedItem: ObjectIdentifier) {
        guard let item = player.currentItem, ObjectIdentifier(item) == expectedItem else { return }
        legibleGroup = legible
        audibleGroup = audible

        var subtitles: [MediaTrack] = []
        legibleOptions = [:]
        if let legible {
            for (index, option) in legible.options.enumerated()
            where !option.hasMediaCharacteristic(.containsOnlyForcedSubtitles) {
                let id = "legible-\(index)"
                legibleOptions[id] = option
                subtitles.append(Self.track(for: option, id: id, kind: .subtitle))
            }
        }

        var audio: [MediaTrack] = []
        audibleOptions = [:]
        if let audible {
            for (index, option) in audible.options.enumerated() {
                let id = "audible-\(index)"
                audibleOptions[id] = option
                audio.append(Self.track(for: option, id: id, kind: .audio))
            }
        }

        let selection = item.currentMediaSelection
        let selectedSubtitle = legible.flatMap { group in selection.selectedMediaOption(in: group) }
        let selectedAudio = audible.flatMap { group in selection.selectedMediaOption(in: group) }
        snapshot.tracks = TrackSelection(
            subtitles: subtitles,
            audio: audio,
            selectedSubtitleID: legibleOptions.first { $0.value == selectedSubtitle }?.key,
            selectedAudioID: audibleOptions.first { $0.value == selectedAudio }?.key
        )
        publish()
    }

    private static func track(for option: AVMediaSelectionOption, id: String, kind: MediaTrack.Kind) -> MediaTrack {
        var details: [String] = []
        if option.hasMediaCharacteristic(.describesMusicAndSoundForAccessibility) {
            details.append("SDH")
        }
        if option.hasMediaCharacteristic(.describesVideoForAccessibility) {
            details.append("Audio Description")
        }
        return MediaTrack(
            id: id,
            kind: kind,
            displayName: option.displayName,
            languageCode: option.extendedLanguageTag ?? option.locale?.identifier,
            detail: details.isEmpty ? nil : details.joined(separator: ", ")
        )
    }
}

/// Owns a periodic time observer and removes it from the player when released, so the engine
/// never needs a deinit that touches main-actor state.
private final class PeriodicTimeObservation: @unchecked Sendable {
    private let player: AVPlayer
    private let token: Any

    init(player: AVPlayer, interval: TimeInterval, handler: @escaping @MainActor @Sendable () -> Void) {
        self.player = player
        token = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: max(0.05, interval), preferredTimescale: 600),
            queue: .main
        ) { _ in
            // The observer is registered on the main queue, so this runs on the main actor.
            MainActor.assumeIsolated {
                handler()
            }
        }
    }

    deinit {
        player.removeTimeObserver(token)
    }
}
