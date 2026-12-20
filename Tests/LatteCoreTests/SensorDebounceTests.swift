import Testing

@testable import LatteCore

@Suite("Sensor debounce and failure streak")
struct SensorDebounceTests {
    @Test("A target counts only when reported twice in a row")
    func debounce() {
        var debounce = SensorDebounce(requiredReadings: 2)
        let first = debounce.register(.portraitClockwise)
        let interrupted = debounce.register(.landscape)
        let again = debounce.register(.portraitClockwise)
        let confirmed = debounce.register(.portraitClockwise)
        let afterFiring = debounce.register(.portraitClockwise)
        #expect(!first && !interrupted && !again)
        #expect(confirmed)
        #expect(!afterFiring, "the streak clears once it fires")
    }

    @Test("Resetting discards a half-collected reading")
    func reset() {
        var debounce = SensorDebounce(requiredReadings: 2)
        _ = debounce.register(.portraitClockwise)
        debounce.reset()
        let afterReset = debounce.register(.portraitClockwise)
        #expect(!afterReset)
    }

    @Test("A failure streak fires at its tolerance and resets")
    func failures() {
        var streak = FailureStreak(tolerance: 3)
        let first = streak.fail()
        let second = streak.fail()
        let third = streak.fail()
        streak.reset()
        let afterReset = streak.fail()
        #expect(!first && !second)
        #expect(third)
        #expect(!afterReset)
    }
}
