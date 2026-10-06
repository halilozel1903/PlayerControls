import Foundation
import Testing
@testable import PlayerControls

@Suite("Time formatting")
struct TimeFormattingTests {
    @Test("Short times use m:ss")
    func shortTimes() {
        #expect(PlaybackTimeFormatter.string(from: 0) == "0:00")
        #expect(PlaybackTimeFormatter.string(from: 9.9) == "0:09")
        #expect(PlaybackTimeFormatter.string(from: 83) == "1:23")
        #expect(PlaybackTimeFormatter.string(from: 3_599) == "59:59")
    }

    @Test("An hour or more uses h:mm:ss")
    func longTimes() {
        #expect(PlaybackTimeFormatter.string(from: 3_600) == "1:00:00")
        #expect(PlaybackTimeFormatter.string(from: 3_723) == "1:02:03")
        #expect(PlaybackTimeFormatter.string(from: 36_000) == "10:00:00")
    }

    @Test("A long reference adds the hour field to short times")
    func referenceAddsHours() {
        #expect(PlaybackTimeFormatter.string(from: 83, reference: 5_400) == "0:01:23")
        #expect(PlaybackTimeFormatter.string(from: 83, reference: 3_134) == "1:23")
    }

    @Test("Invalid times are safe")
    func invalidTimes() {
        #expect(PlaybackTimeFormatter.string(from: -5) == "0:00")
        #expect(PlaybackTimeFormatter.string(from: .nan) == "--:--")
        #expect(PlaybackTimeFormatter.string(from: .infinity) == "--:--")
    }

    @Test("Remaining time rounds up and has a minus sign")
    func remaining() {
        #expect(PlaybackTimeFormatter.remainingString(time: 600, duration: 3_134) == "-42:14")
        #expect(PlaybackTimeFormatter.remainingString(time: 3_133.2, duration: 3_134) == "-0:01")
        #expect(PlaybackTimeFormatter.remainingString(time: 3_134, duration: 3_134) == "-0:00")
        #expect(PlaybackTimeFormatter.remainingString(time: 0, duration: 5_400) == "-1:30:00")
        #expect(PlaybackTimeFormatter.remainingString(time: 0, duration: 0) == "--:--")
    }
}
