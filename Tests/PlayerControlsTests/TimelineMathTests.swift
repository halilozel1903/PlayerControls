import CoreGraphics
import Foundation
import Testing
@testable import PlayerControls

@Suite("Timeline math")
struct TimelineMathTests {
    @Test("Progress and time convert both ways and clamp")
    func progressRoundTrip() {
        #expect(TimelineMath.progress(of: 50, duration: 200) == 0.25)
        #expect(TimelineMath.progress(of: -10, duration: 200) == 0)
        #expect(TimelineMath.progress(of: 500, duration: 200) == 1)
        #expect(TimelineMath.progress(of: 50, duration: 0) == 0)
        #expect(TimelineMath.progress(of: 50, duration: .nan) == 0)
        #expect(TimelineMath.time(atProgress: 0.25, duration: 200) == 50)
        #expect(TimelineMath.time(atProgress: 1.5, duration: 200) == 200)
    }

    @Test("Clamp keeps times inside the duration")
    func clamp() {
        #expect(TimelineMath.clamp(-3, duration: 100) == 0)
        #expect(TimelineMath.clamp(130, duration: 100) == 100)
        #expect(TimelineMath.clamp(42, duration: 100) == 42)
        #expect(TimelineMath.clamp(.nan, duration: 100) == 0)
        // An unknown duration only clamps at zero.
        #expect(TimelineMath.clamp(130, duration: 0) == 130)
    }

    @Test("Remaining time is never negative")
    func remaining() {
        #expect(TimelineMath.remaining(time: 30, duration: 100) == 70)
        #expect(TimelineMath.remaining(time: 130, duration: 100) == 0)
        #expect(TimelineMath.remaining(time: 30, duration: 0) == 0)
    }

    @Test("A location on the bar maps to a time")
    func location() {
        #expect(TimelineMath.time(atLocation: 150, width: 300, duration: 600) == 300)
        #expect(TimelineMath.time(atLocation: -20, width: 300, duration: 600) == 0)
        #expect(TimelineMath.time(atLocation: 20, width: 0, duration: 600) == 0)
    }

    @Test("Moving away from the bar scrubs more finely")
    func fineScrubRate() {
        #expect(TimelineMath.fineScrubRate(verticalOffset: 0) == 1)
        #expect(TimelineMath.fineScrubRate(verticalOffset: -59) == 1)
        #expect(TimelineMath.fineScrubRate(verticalOffset: 80) == 0.5)
        #expect(TimelineMath.fineScrubRate(verticalOffset: -150) == 0.25)
        #expect(TimelineMath.fineScrubRate(verticalOffset: 400) == 0.1)
    }

    @Test("A swipe across the full width covers the duration")
    func swipeDelta() {
        #expect(TimelineMath.swipeDelta(translation: 300, width: 300, duration: 600) == 600)
        #expect(TimelineMath.swipeDelta(translation: -75, width: 300, duration: 600) == -150)
        #expect(TimelineMath.swipeDelta(translation: 150, width: 300, duration: 600, rate: 0.5) == 150)
        #expect(TimelineMath.swipeDelta(translation: 150, width: 0, duration: 600) == 0)
    }

    @Test("A drag moves from its start and stays inside the timeline")
    func scrubTime() {
        #expect(TimelineMath.scrubTime(from: 100, translation: 30, width: 300, duration: 600) == 160)
        #expect(TimelineMath.scrubTime(from: 100, translation: 30, verticalOffset: 90, width: 300, duration: 600) == 130)
        #expect(TimelineMath.scrubTime(from: 100, translation: -300, width: 300, duration: 600) == 0)
        #expect(TimelineMath.scrubTime(from: 500, translation: 300, width: 300, duration: 600) == 600)
    }

    @Test("Points convert to a snap tolerance in seconds")
    func pointsToSeconds() {
        #expect(TimelineMath.seconds(forPoints: 64, width: 256, duration: 600) == 150)
        #expect(TimelineMath.seconds(forPoints: 10, width: 0, duration: 600) == 0)
    }

    @Test("The preview bubble stays inside the bar")
    func bubbleOffset() {
        #expect(TimelineMath.bubbleOffset(progress: 0.5, width: 1000, bubbleWidth: 200) == 400)
        #expect(TimelineMath.bubbleOffset(progress: 0, width: 1000, bubbleWidth: 200) == 0)
        #expect(TimelineMath.bubbleOffset(progress: 1, width: 1000, bubbleWidth: 200) == 800)
        #expect(TimelineMath.bubbleOffset(progress: 0.5, width: 100, bubbleWidth: 200) == 0)
    }
}

@Suite("D-pad scrub steps")
struct ScrubStepperTests {
    @Test("Single presses move by the base step")
    func singlePresses() {
        var stepper = ScrubStepper()
        let forward = stepper.step(.forward, duration: 3_134, at: 0)
        #expect(forward == 10)
        let backward = stepper.step(.backward, duration: 3_134, at: 5)
        #expect(backward == -10)
        let later = stepper.step(.backward, duration: 3_134, at: 10)
        #expect(later == -10)
    }

    @Test("Quick repeats accelerate up to the last multiplier")
    func acceleration() {
        var stepper = ScrubStepper()
        var steps: [TimeInterval] = []
        for press in 0..<7 {
            steps.append(stepper.step(.forward, duration: 3_134, at: Double(press) * 0.3))
        }
        #expect(steps == [10, 10, 20, 30, 60, 60, 60])
    }

    @Test("Changing direction starts over")
    func directionChange() {
        var stepper = ScrubStepper()
        _ = stepper.step(.forward, duration: 3_134, at: 0)
        _ = stepper.step(.forward, duration: 3_134, at: 0.2)
        _ = stepper.step(.forward, duration: 3_134, at: 0.4)
        let reversed = stepper.step(.backward, duration: 3_134, at: 0.6)
        #expect(reversed == -10)
    }

    @Test("Reset forgets earlier presses")
    func reset() {
        var stepper = ScrubStepper()
        _ = stepper.step(.forward, duration: 3_134, at: 0)
        _ = stepper.step(.forward, duration: 3_134, at: 0.2)
        stepper.reset()
        let next = stepper.step(.forward, duration: 3_134, at: 0.4)
        #expect(next == 10)
    }

    @Test("Short clips use smaller steps")
    func baseStep() {
        #expect(ScrubStepper.baseStep(forDuration: 3_134) == 10)
        #expect(ScrubStepper.baseStep(forDuration: 300) == 3)
        #expect(ScrubStepper.baseStep(forDuration: 30) == 1)
        #expect(ScrubStepper.baseStep(forDuration: 0) == 10)
    }

    @Test("Skip button symbols")
    func skipSymbols() {
        #expect(SkipSymbol.backward(for: 10) == "gobackward.10")
        #expect(SkipSymbol.forward(for: 15) == "goforward.15")
        #expect(SkipSymbol.forward(for: 12) == "goforward")
        #expect(SkipSymbol.backward(for: 10.5) == "gobackward")
    }
}
