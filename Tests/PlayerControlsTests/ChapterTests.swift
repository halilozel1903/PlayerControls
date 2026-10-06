import Foundation
import Testing
@testable import PlayerControls

@Suite("Chapters")
struct ChapterTests {
    // Deliberately out of order: every lookup sorts by start.
    let chapters = [
        Chapter(title: "Whiteout", start: 680),
        Chapter(title: "Previously", start: 0),
        Chapter(title: "The Station", start: 115),
        Chapter(title: "The Signal", start: 1_430),
    ]

    @Test("The chapter at a time")
    func chapterAt() {
        #expect(chapters.chapter(at: 0)?.title == "Previously")
        #expect(chapters.chapter(at: 114.9)?.title == "Previously")
        #expect(chapters.chapter(at: 115)?.title == "The Station")
        #expect(chapters.chapter(at: 3_000)?.title == "The Signal")
        #expect(chapters.index(at: 700) == 2)
    }

    @Test("Before the first chapter there is none")
    func beforeFirst() {
        let late = [Chapter(title: "Act One", start: 30)]
        #expect(late.chapter(at: 10) == nil)
        #expect(late.index(at: 10) == nil)
    }

    @Test("Chapter ends are the next start or the duration")
    func ends() {
        let station = chapters.sortedByStart[1]
        #expect(chapters.end(of: station, duration: 3_134) == 680)
        let last = chapters.sortedByStart[3]
        #expect(chapters.end(of: last, duration: 3_134) == 3_134)
    }

    @Test("Next and previous chapter targets")
    func navigation() {
        #expect(chapters.nextStart(after: 200) == 680)
        #expect(chapters.nextStart(after: 2_000) == nil)
        // Well into a chapter: back to its start.
        #expect(chapters.previousStart(before: 700) == 680)
        // Just after a start: the chapter before.
        #expect(chapters.previousStart(before: 682) == 115)
        // In the first chapter it stays at the start.
        #expect(chapters.previousStart(before: 1) == 0)
    }

    @Test("Snapping lands on a nearby chapter start")
    func snapping() {
        #expect(chapters.snap(677, tolerance: 4) == 680)
        #expect(chapters.snap(684, tolerance: 4) == 680)
        #expect(chapters.snap(690, tolerance: 4) == 690)
        // The start of the timeline is not a snap target.
        #expect(chapters.snap(2, tolerance: 4) == 2)
        #expect(chapters.snap(677, tolerance: 0) == 677)
    }

    @Test("The nearest start wins when two are in range")
    func nearestSnap() {
        let close = [Chapter(title: "A", start: 100), Chapter(title: "B", start: 106)]
        #expect(close.snap(104, tolerance: 5) == 106)
        #expect(close.snap(102, tolerance: 5) == 100)
    }

    @Test("Tick marks skip the start and anything past the end")
    func ticks() {
        let ticks = chapters.tickProgress(duration: 2_000)
        let expected: [Double] = [0.0575, 0.34, 0.715]
        #expect(ticks == expected)
        let short = chapters.tickProgress(duration: 1_000)
        #expect(short.count == 2)
        #expect(chapters.tickProgress(duration: 0).isEmpty)
    }

    @Test("Chapter IDs default to start and title")
    func ids() {
        #expect(Chapter(title: "Intro", start: 12).id == "12.0-Intro")
        #expect(Chapter(id: "c1", title: "Intro", start: 12).id == "c1")
    }
}

@Suite("Skip windows")
struct SkipWindowTests {
    let intro = SkipWindow(kind: .intro, start: 45, end: 115)

    @Test("Default titles")
    func titles() {
        #expect(intro.title == "Skip Intro")
        #expect(SkipWindow(kind: .recap, start: 0, end: 40).title == "Skip Recap")
        #expect(SkipWindow(kind: .credits, start: 3_000, end: 3_134).title == "Skip Credits")
        #expect(SkipWindow(kind: .intro, start: 1, end: 2, title: "Skip Opening").title == "Skip Opening")
    }

    @Test("The window excludes its end")
    func contains() {
        #expect(!intro.contains(44.9))
        #expect(intro.contains(45))
        #expect(intro.contains(114.9))
        #expect(!intro.contains(115))
    }

    @Test("The button hides while scrubbing and in the last second")
    func visibility() {
        #expect(intro.isButtonVisible(at: 60, isScrubbing: false))
        #expect(!intro.isButtonVisible(at: 60, isScrubbing: true))
        #expect(!intro.isButtonVisible(at: 114.5, isScrubbing: false))
        #expect(!intro.isButtonVisible(at: 20, isScrubbing: false))
    }

    @Test("Reversed bounds are put in order")
    func reversed() {
        let window = SkipWindow(kind: .recap, start: 40, end: 10)
        #expect(window.start == 10)
        #expect(window.end == 40)
    }

    @Test("The earliest visible window wins")
    func visibleWindow() {
        let windows = [
            SkipWindow(kind: .credits, start: 3_000, end: 3_134),
            SkipWindow(kind: .recap, start: 0, end: 50),
            intro,
        ]
        #expect(windows.visibleWindow(at: 10, isScrubbing: false)?.kind == .recap)
        #expect(windows.visibleWindow(at: 47, isScrubbing: false)?.kind == .recap)
        #expect(windows.visibleWindow(at: 60, isScrubbing: false)?.kind == .intro)
        #expect(windows.visibleWindow(at: 60, isScrubbing: true) == nil)
        #expect(windows.visibleWindow(at: 500, isScrubbing: false) == nil)
    }
}

@Suite("Buffered ranges")
struct BufferMathTests {
    @Test("Overlapping and close ranges merge")
    func merge() {
        let merged = BufferMath.merged([
            TimeRange(start: 50, end: 80),
            TimeRange(start: 0, end: 30),
            TimeRange(start: 30.2, end: 40),
            TimeRange(start: 70, end: 90),
            TimeRange(start: 5, end: 5),
        ])
        #expect(merged == [TimeRange(start: 0, end: 40), TimeRange(start: 50, end: 90)])
    }

    @Test("Non-finite ranges are dropped")
    func invalid() {
        let merged = BufferMath.merged([TimeRange(start: 0, end: .infinity), TimeRange(start: .nan, end: 4)])
        #expect(merged.isEmpty)
    }

    @Test("Seconds buffered ahead of the playhead")
    func ahead() {
        let ranges = [TimeRange(start: 0, end: 30), TimeRange(start: 60, end: 100)]
        #expect(BufferMath.bufferedAhead(of: 10, in: ranges) == 20)
        #expect(BufferMath.bufferedAhead(of: 45, in: ranges) == 0)
        #expect(BufferMath.bufferedAhead(of: 70, in: ranges) == 30)
    }

    @Test("Segments are fractions of the duration")
    func segments() {
        let segments = BufferMath.segments([TimeRange(start: 50, end: 100), TimeRange(start: 150, end: 400)], duration: 200)
        #expect(segments == [0.25...0.5, 0.75...1])
        #expect(BufferMath.segments([TimeRange(start: 0, end: 10)], duration: 0).isEmpty)
    }
}
