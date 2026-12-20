import Testing

@testable import LatteUI

/// A hand-released operation, so a test can hold the gate open.
@MainActor
private final class Probe {
    var log: [String] = []
    var release: CheckedContinuation<Void, Never>?

    func hold(_ name: String) async {
        log.append("\(name) started")
        await withCheckedContinuation { release = $0 }
        log.append("\(name) finished")
    }
}

@Suite("Operation gate")
@MainActor
struct OperationGateTests {
    @Test("Operations asked for while one is running wait their turn and run in order")
    func queueInOrder() async {
        let gate = OperationGate(clock: ImmediateClock())
        let probe = Probe()
        let first = Task { @MainActor in
            await gate.perform(.refreshing) { await probe.hold("first") }
        }
        while probe.release == nil { await Task.yield() }
        let second = Task { @MainActor in
            await gate.perform(.rotating(.portraitClockwise, arranges: false)) { probe.log.append("second ran") }
        }
        let third = Task { @MainActor in
            await gate.perform(.arranging(.centered(.left))) { probe.log.append("third ran") }
        }
        for _ in 0..<20 { await Task.yield() }
        #expect(probe.log == ["first started"], "the queued operations do not start early")
        #expect(gate.isWorking && gate.activity == .refreshing)

        probe.release?.resume()
        _ = await first.value
        _ = await second.value
        _ = await third.value
        #expect(probe.log == ["first started", "first finished", "second ran", "third ran"])
        #expect(!gate.isWorking && gate.activity == nil)
    }

    @Test("Automatic work is dropped while the gate is held, and a poll never runs then")
    func unqueuedIsDropped() async {
        let gate = OperationGate(clock: ImmediateClock())
        let probe = Probe()
        let first = Task { @MainActor in
            await gate.perform(.refreshing) { await probe.hold("first") }
        }
        while probe.release == nil { await Task.yield() }

        let ran = await gate.perform(.autoRotating(.landscape), queued: false) { probe.log.append("auto ran") }
        let polled = await gate.poll { probe.log.append("poll ran") }
        #expect(!ran && !polled)
        #expect(probe.log == ["first started"])

        probe.release?.resume()
        _ = await first.value
        #expect(!gate.isWorking)
        let later = await gate.perform(.autoRotating(.landscape), queued: false) { probe.log.append("auto ran") }
        #expect(later && probe.log.last == "auto ran")
    }
}
