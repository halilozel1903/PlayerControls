import AVFoundation
import Foundation
import PlayerControls

/// A made-up episode from "Kinoro", a fictional streaming service. No video ships with the demo:
/// the preview engine plays a fixed timeline over a generated backdrop.
enum DemoContent {
    static let brand = "KINORO"
    static let showTitle = "The Long Static"
    static let episodeLine = "Season 1 · Episode 3 · Northern Signal"
    static let shortEpisodeLine = "S1 · E3 · Northern Signal"
    static let synopsis = "A storm cuts the research station off from the mainland, and the night-shift radio operator hears a voice on a frequency nobody has used in forty years."
    static let metadata = "2026 · TV-14 · 52 min · 4K · Dolby Atmos"

    /// 52:14.
    static let duration: TimeInterval = 3_134

    static let chapters: [Chapter] = [
        Chapter(title: "Previously", start: 0),
        Chapter(title: "Opening Titles", start: 45),
        Chapter(title: "The Station", start: 115),
        Chapter(title: "Whiteout", start: 680),
        Chapter(title: "The Signal", start: 1_430),
        Chapter(title: "Below the Ice", start: 2_140),
        Chapter(title: "Daybreak", start: 2_760),
        Chapter(title: "End Credits", start: 3_020),
    ]

    static let skipWindows: [SkipWindow] = [
        SkipWindow(kind: .recap, start: 0, end: 38),
        SkipWindow(kind: .intro, start: 45, end: 115),
        SkipWindow(kind: .credits, start: 3_020, end: 3_134),
    ]

    static let upNext: [(title: String, detail: String)] = [
        ("E4 · Dead Reckoning", "49 min"),
        ("E5 · The Quiet Hours", "55 min"),
        ("E6 · Thaw", "58 min"),
    ]

    /// Apple's public HTTP Live Streaming example with subtitles and alternate audio, to try the
    /// live `AVPlayer` engine. Needs a network connection.
    static let testStreamURL = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8")!

    /// The episode on the preview engine.
    @MainActor
    static func previewModel(
        position: TimeInterval,
        isPlaying: Bool,
        simulatesPlayback: Bool = false,
        configuration: PlayerControlsConfiguration = .standard,
        compactSubtitle: Bool = false
    ) -> PlayerModel {
        let engine = PreviewPlaybackEngine(
            duration: duration,
            position: position,
            isPlaying: isPlaying,
            bufferedAhead: 140,
            simulatesPlayback: simulatesPlayback
        )
        #if os(tvOS)
        let thumbnailSize = CGSize(width: 640, height: 360)
        #else
        let thumbnailSize = CGSize(width: 432, height: 243)
        #endif
        return PlayerModel(
            engine: engine,
            title: showTitle,
            subtitle: compactSubtitle ? shortEpisodeLine : episodeLine,
            chapters: chapters,
            skipWindows: skipWindows,
            thumbnails: PreviewThumbnailProvider(duration: duration, pixelSize: thumbnailSize),
            configuration: configuration
        )
    }

    /// The test stream on a real `AVPlayer`, paused until `play()`.
    @MainActor
    static func streamModel() -> PlayerModel {
        let player = AVPlayer(url: testStreamURL)
        return PlayerModel(
            player: player,
            title: "Test Stream",
            subtitle: "Apple HLS example · network",
            generatesThumbnails: false
        )
    }
}
