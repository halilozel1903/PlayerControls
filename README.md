<p align="center">
  <img src="docs/banner.svg" alt="PlayerControls: custom video player controls for SwiftUI on Apple TV and iPhone" width="100%">
</p>

<p align="center">
  <a href="https://github.com/halilozel1903/PlayerControls/actions/workflows/ci.yml"><img src="https://github.com/halilozel1903/PlayerControls/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Swift-6.2%2B-F05138?logo=swift&logoColor=white" alt="Swift 6.2 or newer">
  <img src="https://img.shields.io/badge/tvOS-17%2B-000000?logo=apple" alt="tvOS 17+">
  <img src="https://img.shields.io/badge/iOS-17%2B-000000?logo=apple" alt="iOS 17+">
  <img src="https://img.shields.io/badge/AVKit-AVFoundation-0A84FF" alt="AVKit and AVFoundation">
  <img src="https://img.shields.io/badge/SPM-compatible-brightgreen" alt="Swift Package Manager">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
</p>

**PlayerControls** replaces the system playback UI with controls you can brand and extend, for SwiftUI on **Apple TV and iPhone**: a scrubber with **thumbnail previews** and **chapter marks**, **Skip Intro**, a **subtitles and audio** panel, ±10 s and an auto-hide timer. On Apple TV the scrubber is driven by the D-pad and the Siri Remote; on iPhone you drag it. Under the hood an `@Observable` model wraps `AVPlayer`, and all the timeline math is plain, tested Swift.

```swift
@State private var model = PlayerModel(
    player: AVPlayer(url: episodeURL),
    title: "The Long Static",
    subtitle: "S1 · E3 · Northern Signal",
    chapters: chapters,
    skipWindows: [SkipWindow(kind: .intro, start: 45, end: 115)]
)

var body: some View {
    PlayerView(model: model)
}
```

## Screenshots

Captured by CI from the example apps on an Apple TV 4K and an iPhone simulator. *Kinoro* and *The Long Static* are made up, and the "video" is a backdrop drawn with SwiftUI shapes on the preview engine.

| Playing | Scrubbing |
| :---: | :---: |
| <img src="docs/screenshots/tv-playing.png" alt="Apple TV: the controls over an arctic night scene with the title, a scrubber with chapter gaps at 23:41, play, back and forward buttons and a Subtitles and Audio button" width="420"> | <img src="docs/screenshots/tv-scrubbing.png" alt="Apple TV: scrubbing ahead to 31:12 with a thumbnail bubble above the scrubber showing the chapter The Signal" width="420"> |
| **Skip Intro** | **Subtitles & Audio** |
| <img src="docs/screenshots/tv-skipintro.png" alt="Apple TV: the controls hidden during the opening titles, with only a focused Skip Intro button in the corner" width="420"> | <img src="docs/screenshots/tv-subtitles.png" alt="Apple TV: the subtitles and audio panel on the right with English SDH subtitles and English 5.1 audio selected" width="420"> |

On iPhone the player sits on top of the episode page and fills the screen in landscape:

| Playing | Scrubbing |
| :---: | :---: |
| <img src="docs/screenshots/iphone-playing.png" alt="iPhone: the inline player with title, skip buttons around play/pause and a scrubber, the episode details and chapters below" width="250"> | <img src="docs/screenshots/iphone-scrubbing.png" alt="iPhone: dragging the scrubber with a thumbnail bubble and the scrub time above it" width="250"> |

## Features

- **One overlay, two platforms**: `PlayerControlsView` adapts its layout and input to the ten-foot Apple TV screen and to a 220-point-tall inline player on iPhone.
- **Scrubbing with thumbnails**: a preview bubble follows the playhead with the frame, the chapter title and the time. Thumbnails come from `AVAssetImageGenerator` (`AssetThumbnailProvider`), from your own trick-play images, or from `PreviewThumbnailProvider` for previews.
- **Apple TV input**: a focusable scrubber; left and right on the D-pad or a click on the edge of the Siri Remote's clickpad scrub, and quick repeats accelerate (10, 10, 20, 30, 60 s). Select or play/pause commits, Menu cancels the scrub, closes the panel or hides the controls. A custom button style draws the focus effect.
- **iPhone input**: tap to show or hide the controls; drag the scrubber, and move your finger up or down away from the bar to scrub at half, a quarter or a tenth of the speed.
- **Chapters**: gaps in the scrubber at every chapter, the current chapter's title, snapping to chapter starts while scrubbing, next and previous chapter.
- **Skip Intro, Recap and Credits**: a button while playback is inside a `SkipWindow`; it hides while you scrub and in the window's last second. On tvOS it takes focus when the controls are hidden.
- **Subtitles and audio**: a panel with every legible and audible `AVMediaSelectionGroup` option (forced-only subtitles hidden, SDH and audio description labelled), or "Off".
- **Buffered ranges**, a buffering spinner, elapsed and remaining time (`m:ss` or `h:mm:ss`), VoiceOver labels and an adjustable scrubber.
- **Auto-hide**: the controls hide after 5 seconds of playback without interaction and come back when paused.
- **No video needed for previews and tests**: `PreviewPlaybackEngine` has a fixed duration and position, and `PreviewThumbnailProvider` draws landscapes with Core Graphics.
- **Swift 6 strict concurrency**: the engine's periodic time observer is removed when it goes away, and every AVFoundation callback hops to the main actor before touching state. Zero dependencies, tested with Swift Testing on iOS and tvOS simulators.

## Installation

In Xcode choose **File › Add Package Dependencies…** and enter:

```
https://github.com/halilozel1903/PlayerControls
```

Or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/halilozel1903/PlayerControls", from: "1.1.0")
]
```

## Usage

### A complete player

`PlayerView` shows the video through an `AVPlayerLayer` and puts the controls on top. Pass `onDismiss` to get a close button on iPhone and to leave the player with Menu on Apple TV. The trailing closure is the backdrop, shown when the engine has no `AVPlayer` (a poster while you use the preview engine, for example).

```swift
import AVFoundation
import PlayerControls
import SwiftUI

struct EpisodePlayer: View {
    @State private var model = PlayerModel(
        player: AVPlayer(url: URL(string: "https://example.com/episode.m3u8")!),
        title: "The Long Static",
        subtitle: "S1 · E3 · Northern Signal",
        chapters: [
            Chapter(title: "Previously", start: 0),
            Chapter(title: "Opening Titles", start: 45),
            Chapter(title: "The Station", start: 115),
            Chapter(title: "Whiteout", start: 680),
        ],
        skipWindows: [
            SkipWindow(kind: .recap, start: 0, end: 38),
            SkipWindow(kind: .intro, start: 45, end: 115),
            SkipWindow(kind: .credits, start: 3_020, end: 3_134),
        ]
    )
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PlayerView(model: model, onDismiss: { dismiss() }) {
            Color.black
        }
        .onAppear { model.play() }
    }
}
```

### Controls for an existing AVPlayer

Already have a video surface? Put the controls over it with one modifier. The model is created once, when the view appears.

```swift
VideoSurface(player: player)
    .playerControls(
        player: player,
        title: "The Long Static",
        chapters: chapters,
        skipWindows: skipWindows
    )
```

If you keep your own `PlayerModel`, use `.playerControls(model)`.

### Configuration

```swift
let model = PlayerModel(
    player: player,
    title: "Trailer",
    configuration: PlayerControlsConfiguration(
        autoHideDelay: 3,          // nil keeps the controls up
        skipInterval: 15,          // the buttons show gobackward.15 / goforward.15
        snapsToChapters: true,
        chapterSnapTolerance: 4,   // seconds, for D-pad scrubbing
        dragSnapDistance: 10,      // points, for drags on iPhone
        showsChapterTicks: true,
        showsTrackMenu: true
    )
)
```

Tint the played part of the scrubber with `.tint(_:)`.

### Thumbnails

`PlayerModel(player:)` grabs thumbnails from the current item's asset every 10 seconds. HTTP Live Streams have no frames `AVAssetImageGenerator` can read, so for HLS serve your own trick-play images:

```swift
struct SpriteThumbnails: ThumbnailProvider {
    let sprites: SpriteSheetCache

    func thumbnail(at time: TimeInterval) async -> Thumbnail? {
        guard let image = await sprites.image(near: time) else { return nil }
        return Thumbnail(image: image, time: time)
    }
}

let model = PlayerModel(player: player, title: "Live Event", thumbnails: SpriteThumbnails(sprites: cache))
```

### Previews and tests without video

```swift
#Preview {
    PlayerView(
        model: PlayerModel(
            engine: PreviewPlaybackEngine(duration: 3_134, position: 1_421, isPlaying: true),
            title: "The Long Static",
            chapters: chapters,
            thumbnails: PreviewThumbnailProvider(duration: 3_134),
            configuration: .alwaysVisible
        )
    ) {
        Image("still").resizable().scaledToFill()
    }
}
```

```swift
@Test @MainActor
func dpadScrubCommits() {
    let engine = PreviewPlaybackEngine(duration: 3_134, position: 300, isPlaying: true)
    let model = PlayerModel(engine: engine, title: "Episode")

    model.step(.forward, at: 0)      // 310, paused while scrubbing
    model.step(.forward, at: 0.2)    // 320
    model.commitScrub()

    #expect(model.playbackTime == 320)
    #expect(model.isPlaying)
}
```

### The timeline math on its own

Everything the views draw comes from pure functions you can reuse in your own UI:

```swift
PlaybackTimeFormatter.string(from: 1_421)                          // "23:41"
PlaybackTimeFormatter.string(from: 83, reference: 5_400)           // "0:01:23"
PlaybackTimeFormatter.remainingString(time: 1_421, duration: 3_134) // "-28:33"

chapters.chapter(at: 700)?.title                                    // "Whiteout"
chapters.snap(677, tolerance: 4)                                    // 680
chapters.tickProgress(duration: 3_134)                              // [0.014, 0.036, 0.217]

SkipWindow(kind: .intro, start: 45, end: 115).isButtonVisible(at: 60, isScrubbing: false) // true

TimelineMath.scrubTime(from: 100, translation: 30, verticalOffset: 90, width: 300, duration: 600) // 130
BufferMath.bufferedAhead(of: 10, in: [TimeRange(start: 0, end: 30)])                             // 20
```

### Your own player

Conform to `PlaybackEngine` to drive the controls from something other than `AVPlayer`:

```swift
@MainActor
final class MyEngine: PlaybackEngine {
    var snapshot = PlaybackSnapshot()
    var onUpdate: ((PlaybackSnapshot) -> Void)?

    func play() { … }
    func pause() { … }
    func seek(to time: TimeInterval) { … }
    func selectSubtitle(_ id: MediaTrack.ID?) { … }
    func selectAudio(_ id: MediaTrack.ID) { … }
}
```

Call `onUpdate?(snapshot)` whenever the position, duration, buffering or tracks change.

## How it works

| | Apple TV | iPhone |
| --- | --- | --- |
| Scrub | D-pad / clickpad edges, accelerating steps (`onMoveCommand`) | Drag with fine scrubbing (`DragGesture`) |
| Commit | Select or play/pause | Lift your finger |
| Cancel | Menu (`onExitCommand`) | Drag back to where you started |
| Show controls | Any click or swipe | Tap |
| Skip Intro | Focused when the controls are hidden | Pill above the scrubber |
| Subtitles & Audio | Side panel, its own focus section | Panel over the player |

`AVPlayerPlaybackEngine` samples the player with `addPeriodicTimeObserver` on the main queue (four times a second while playing, and whenever time jumps), watches `timeControlStatus` and `currentItem` with KVO, reads `loadedTimeRanges` for the buffered track, and loads the legible and audible `AVMediaSelectionGroup`s asynchronously for every new item. The time observer lives in a small box that removes it from the player when the engine is released.

`PlayerModel` keeps playback and scrubbing apart: while you scrub, playback pauses and the controls show `scrubTime`; committing seeks once, precisely, and resumes if it was playing.

## Example apps

The `Example` folder contains *Kinoro*, a made-up streaming service, for Apple TV and iPhone. Play runs the episode on the preview engine over a generated backdrop; Test Stream plays Apple's public HLS example on a real `AVPlayer` (network required), with its subtitles and alternate audio. The project uses [XcodeGen](https://github.com/yonaskolb/XcodeGen) so no project file has to live in the repo:

```bash
brew install xcodegen
cd Example && xcodegen generate
open PlayerControlsDemo.xcodeproj
```

Run the `PlayerDemoTV` scheme on an Apple TV simulator and `PlayerDemoPhone` on an iPhone. Launch with `-screenshot playing|scrubbing|skipintro|subtitles` to open a fixed scene, as CI does for the screenshots above.

## Requirements

- Xcode 26 or later (Swift 6.2 or newer); built and tested with Xcode 27 and Swift 6.4
- tvOS 17+, iOS 17+

## Contributing

Issues and pull requests are welcome. Please run the tests on both platforms before opening a PR:

```bash
bash scripts/test.sh iOS
bash scripts/test.sh tvOS
```

## License

PlayerControls is available under the MIT license. See [LICENSE](LICENSE).
