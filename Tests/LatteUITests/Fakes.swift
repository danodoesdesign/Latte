import Foundation
import LatteCore
import os

@testable import LatteUI

/// A display controller with scripted answers and a record of what was asked.
actor FakeDisplayController: DisplayControlling {
    struct Failure: Error {}

    var sensorResult: Result<DisplayRotation?, Error> = .success(.landscape)
    var macOSRotation: DisplayRotation = .landscape
    var refreshCount = 0
    var rotations: [DisplayRotation] = []
    var brightnessWrites: [Int] = []
    var placements: [DisplayPlacement] = []

    private let info = EspressoDisplayInfo(
        displayID: 900, name: "eD17P(2023)", vendorID: 0x1670, productID: 1, serialNumber: 1)

    var refreshError: Error?
    var arrangementError: Error?

    func setSensor(_ result: Result<DisplayRotation?, Error>) { sensorResult = result }
    func setRefreshError(_ error: Error?) { refreshError = error }
    func setArrangementError(_ error: Error?) { arrangementError = error }

    private func snapshot() -> DisplaySnapshot {
        DisplaySnapshot(
            display: info,
            brightness: 68,
            maximumBrightness: 100,
            sensorRotation: try? sensorResult.get(),
            macOSRotation: macOSRotation
        )
    }

    private func geometry() -> DisplayGeometrySnapshot {
        DisplayGeometrySnapshot(layout: PreviewLayouts.laptopPair, placement: .centered(.above))
    }

    func refresh() async throws -> DisplaySnapshot {
        refreshCount += 1
        if let refreshError { throw refreshError }
        return snapshot()
    }

    func readSensorRotation() async throws -> DisplayRotation? {
        try sensorResult.get()
    }

    func readMacOSRotation() async throws -> DisplayRotation {
        macOSRotation
    }

    func arrangementSnapshot() async throws -> DisplayGeometrySnapshot {
        if let arrangementError { throw arrangementError }
        return geometry()
    }

    @discardableResult
    func arrange(_ placement: DisplayPlacement) async throws -> DisplayGeometrySnapshot {
        placements.append(placement)
        return geometry()
    }

    func writeBrightness(_ value: Int) async throws {
        brightnessWrites.append(value)
    }

    func setBrightness(_ value: Int) async throws -> DisplaySnapshot {
        brightnessWrites.append(value)
        return snapshot()
    }

    func setRotation(_ rotation: DisplayRotation) async throws -> DisplaySnapshot {
        rotations.append(rotation)
        macOSRotation = rotation
        return snapshot()
    }

    func setRotation(
        _ rotation: DisplayRotation,
        placement: DisplayPlacement,
        fallbackPlacement: DisplayPlacement?
    ) async throws -> DisplaySnapshot {
        rotations.append(rotation)
        placements.append(placement)
        macOSRotation = rotation
        return snapshot()
    }
}

/// A Mac backlight that remembers what was written to it.
final class FakeMacBrightness: MacBrightnessSource, @unchecked Sendable {
    struct Unreadable: Error {}

    private let state = OSAllocatedUnfairLock<(value: Double, writes: [Double], fails: Bool)>(
        initialState: (0.5, [], false))

    var value: Double {
        get { state.withLock { $0.value } }
        set { state.withLock { $0.value = newValue } }
    }

    /// Whether reads throw, as DisplayServices does with no readable display.
    var fails: Bool {
        get { state.withLock { $0.fails } }
        set { state.withLock { $0.fails = newValue } }
    }

    var writes: [Double] {
        state.withLock { $0.writes }
    }

    func read() throws -> Double {
        try state.withLock {
            if $0.fails { throw Unreadable() }
            return $0.value
        }
    }

    func write(_ brightness: Double) throws {
        state.withLock {
            $0.value = brightness
            $0.writes.append(brightness)
        }
    }
}

struct FakeLoginItem: LoginItemManaging {
    var isEnabled = false
    func setEnabled(_ isEnabled: Bool) throws {}
}

/// A clock whose sleeps return at once, so scheduled work runs immediately.
struct ImmediateClock: Clock {
    typealias Instant = ContinuousClock.Instant

    var now: Instant { ContinuousClock().now }
    var minimumResolution: Duration { .zero }

    func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try Task.checkCancellation()
    }
}

/// A fresh, empty defaults suite for one test.
func makeTestDefaults() -> UserDefaults {
    let suite = "LatteUITests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

@MainActor
func makeModel(
    controller: FakeDisplayController,
    macBrightness: FakeMacBrightness = FakeMacBrightness(),
    defaults: UserDefaults? = nil
) -> DisplayControlModel {
    let defaults = defaults ?? makeTestDefaults()
    let model = DisplayControlModel(
        controller: controller,
        defaults: defaults,
        macBrightness: macBrightness,
        loginItem: FakeLoginItem(),
        clock: ImmediateClock()
    )
    model.isConnected = true
    model.displayName = "eD17P(2023)"
    model.maximumBrightness = 100
    model.macOSRotation = .landscape
    model.currentPlacement = .centered(.above)
    model.layout = PreviewLayouts.laptopPair
    return model
}
