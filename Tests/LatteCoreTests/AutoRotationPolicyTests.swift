import Testing

@testable import LatteCore

@Suite("Auto-rotation policy")
struct AutoRotationPolicyTests {
    @Test("A landscape reading never flips a landscape display")
    func landscapeNeverFlips() {
        #expect(AutoRotationPolicy.rotation(forSensor: .landscapeFlipped, current: .landscape) == nil)
        #expect(AutoRotationPolicy.rotation(forSensor: .landscape, current: .landscapeFlipped) == nil)
        #expect(AutoRotationPolicy.rotation(forSensor: .landscape, current: .landscape) == nil)
    }

    @Test("A landscape reading brings a portrait display back to 0°")
    func landscapeRestoresFromPortrait() {
        #expect(AutoRotationPolicy.rotation(forSensor: .landscape, current: .portraitClockwise) == .landscape)
        #expect(
            AutoRotationPolicy.rotation(forSensor: .landscapeFlipped, current: .portraitCounterclockwise) == .landscape)
    }

    @Test("Portrait readings rotate to that portrait unless already there")
    func portraitReadings() {
        #expect(AutoRotationPolicy.rotation(forSensor: .portraitClockwise, current: .landscape) == .portraitClockwise)
        #expect(
            AutoRotationPolicy.rotation(forSensor: .portraitCounterclockwise, current: .portraitClockwise)
                == .portraitCounterclockwise)
        #expect(AutoRotationPolicy.rotation(forSensor: .portraitClockwise, current: .portraitClockwise) == nil)
    }
}
