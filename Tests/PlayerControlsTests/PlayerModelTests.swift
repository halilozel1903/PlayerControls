import Foundation
import Testing
@testable import PlayerControls

@MainActor
@Suite("Player model")
struct PlayerModelTests {
    let chapters = [
        Chapter(title: "Previously", start: 0),
        Chapter(title: "Opening", start: 45),
        Chapter(title: "The Station", start: 115),
        Chapter(title: "Whiteout", start: 680),
    ]

    func makeModel(position: TimeInterval = 300, isPlaying: Bool = true) -> (PlayerModel, PreviewPlaybackEngine) {
        let engine = PreviewPlaybackEngine(duration: 3_134, position: position, isPlaying: isPlaying)
        let model = PlayerModel(
            engine: engine,
            title: "The Long Static",
            subtitle: "S1 · E3",
            chapters: chapters,
            skipWindows: [SkipWindow(kind: .intro, start: 45, end: 115)],
            thumbnails: PreviewThumbnailProvider(duration: 3_134, pixelSize: CGSize(width: 32, height: 18)),
            configuration: .alwaysVisible
        )
        return (model, engine)
    }

    @Test("The model mirrors the engine")
    func mirrorsEngine() {
        let (model, engine) = makeModel()
        #expect(model.duration == 3_134)
        #expect(model.playbackTime == 300)
        #expect(model.isPlaying)
        #expect(model.elapsedText == "5:00")
        #expect(model.remainingText == "-47:14")
        #expect(model.currentChapter?.title == "The Station")
        engine.advance(by: 10)
        #expect(model.playbackTime == 310)
    }

    @Test("Play, pause and the skip buttons")
    func transport() {
        let (model, engine) = makeModel()
        model.togglePlayPause()
        #expect(!model.isPlaying)
        model.skipForward()
        #expect(model.playbackTime == 310)
        model.skipBackward()
        model.skipBackward()
        #expect(model.playbackTime == 290)
        #expect(engine.seeks == [310, 300, 290])
        model.togglePlayPause()
        #expect(model.isPlaying)
    }

    @Test("Skips stop at both ends")
    func skipBounds() {
        let (model, _) = makeModel(position: 4)
        model.skipBackward()
        #expect(model.playbackTime == 0)
        model.seek(to: 3_130)
        model.skipForward()
        #expect(model.playbackTime == 3_134)
    }

    @Test("D-pad scrubbing pauses, previews and commits")
    func dpadScrub() {
        let (model, engine) = makeModel()
        model.step(.forward, at: 0)
        #expect(model.isScrubbing)
        #expect(!engine.snapshot.isPlaying)
        #expect(model.scrubTime == 310)
        // The playhead has not moved yet.
        #expect(model.playbackTime == 300)
        model.step(.forward, at: 0.2)
        model.step(.forward, at: 0.4)
        #expect(model.scrubTime == 340)
        #expect(model.displayTime == 340)
        model.commitScrub()
        #expect(!model.isScrubbing)
        #expect(model.playbackTime == 340)
        #expect(model.isPlaying)
    }

    @Test("Cancelling a scrub keeps the position and resumes")
    func cancelScrub() {
        let (model, engine) = makeModel()
        model.scrub(to: 1_000)
        model.cancelScrub()
        #expect(!model.isScrubbing)
        #expect(model.playbackTime == 300)
        #expect(engine.seeks.isEmpty)
        #expect(model.isPlaying)
    }

    @Test("A paused scrub stays paused after commit")
    func pausedScrub() {
        let (model, _) = makeModel(isPlaying: false)
        model.scrub(to: 900)
        model.commitScrub()
        #expect(model.playbackTime == 900)
        #expect(!model.isPlaying)
    }

    @Test("Scrubbing snaps to chapter starts")
    func snapping() {
        let (model, _) = makeModel()
        model.scrub(to: 678)
        #expect(model.scrubTime == 680)
        model.scrub(to: 678, snapTolerance: 0)
        #expect(model.scrubTime == 678)
        model.configuration.snapsToChapters = false
        model.scrub(to: 677)
        #expect(model.scrubTime == 677)
    }

    @Test("The scrub thumbnail loads for the scrub position")
    func scrubThumbnail() async throws {
        let (model, _) = makeModel()
        model.scrub(to: 1_427)
        for _ in 0..<100 where model.scrubThumbnail == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.scrubThumbnail?.time == 1_420)
        model.commitScrub()
        #expect(model.scrubThumbnail == nil)
    }

    @Test("Skip Intro shows inside the window and seeks to its end")
    func skipIntro() {
        let (model, _) = makeModel(position: 60)
        #expect(model.visibleSkipWindow?.title == "Skip Intro")
        model.beginScrubbing()
        #expect(model.visibleSkipWindow == nil)
        model.cancelScrub()
        model.skipVisibleWindow()
        #expect(model.playbackTime == 115)
        #expect(model.visibleSkipWindow == nil)
    }

    @Test("Chapter navigation")
    func chapterNavigation() {
        let (model, _) = makeModel(position: 300)
        model.nextChapter()
        #expect(model.playbackTime == 680)
        model.previousChapter()
        #expect(model.playbackTime == 115)
    }

    @Test("Track selection goes through the engine")
    func tracks() {
        let (model, engine) = makeModel()
        #expect(model.showsTrackButton)
        model.selectSubtitle("sub-es")
        #expect(model.tracks.selectedSubtitle?.displayName == "Español")
        #expect(engine.snapshot.tracks.selectedSubtitleID == "sub-es")
        model.selectSubtitle(nil)
        #expect(model.tracks.subtitleSummary == "Off")
        model.selectAudio("audio-es")
        #expect(model.tracks.selectedAudioID == "audio-es")
    }

    @Test("The track panel keeps the controls up and ends a scrub")
    func trackPanel() {
        let (model, _) = makeModel()
        model.scrub(to: 1_000)
        model.presentTrackPanel()
        #expect(model.isTrackPanelPresented)
        #expect(!model.isScrubbing)
        model.hideControls()
        #expect(model.controlsVisible)
        model.dismissTrackPanel()
        model.hideControls()
        #expect(!model.controlsVisible)
    }

    @Test("Pausing brings the controls back")
    func pauseShowsControls() {
        let (model, _) = makeModel()
        model.hideControls()
        #expect(!model.controlsVisible)
        model.pause()
        #expect(model.controlsVisible)
    }

    @Test("Controls hide after the delay while playing")
    func autoHide() async throws {
        let engine = PreviewPlaybackEngine(duration: 600, position: 10, isPlaying: true)
        let model = PlayerModel(
            engine: engine,
            title: "Clip",
            configuration: PlayerControlsConfiguration(autoHideDelay: 0.05)
        )
        #expect(model.controlsVisible)
        for _ in 0..<100 where model.controlsVisible {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(!model.controlsVisible)
    }

    @Test("Chapter ticks and buffered segments for the scrubber")
    func scrubberData() {
        let (model, _) = makeModel()
        #expect(model.chapterTicks.count == 3)
        #expect(model.bufferedSegments.count == 1)
        model.configuration.showsChapterTicks = false
        #expect(model.chapterTicks.isEmpty)
    }
}
