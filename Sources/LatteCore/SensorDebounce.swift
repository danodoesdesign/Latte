/// Requires the same rotation target to be reported on consecutive polls
/// before acting on it. The accelerometer can report a passing orientation
/// while the panel is being turned, so a single reading is not enough.
public struct SensorDebounce: Sendable, Equatable {
    public let requiredReadings: Int
    private var pending: DisplayRotation?
    private var readings = 0

    public init(requiredReadings: Int = 2) {
        self.requiredReadings = max(1, requiredReadings)
    }

    /// Records a target reading. Returns `true` once the same target has been
    /// seen `requiredReadings` times in a row, and clears the streak.
    public mutating func register(_ target: DisplayRotation) -> Bool {
        if pending == target {
            readings += 1
        } else {
            pending = target
            readings = 1
        }
        guard readings >= requiredReadings else { return false }
        reset()
        return true
    }

    public mutating func reset() {
        pending = nil
        readings = 0
    }
}

/// Counts consecutive failures and reports when they reach a tolerance, so a
/// single garbled reply while the panel is being handled is not an error.
public struct FailureStreak: Sendable, Equatable {
    public let tolerance: Int
    public private(set) var count = 0

    public init(tolerance: Int) {
        self.tolerance = max(1, tolerance)
    }

    /// Records a failure. Returns `true` when the streak has reached the tolerance.
    public mutating func fail() -> Bool {
        count += 1
        return count >= tolerance
    }

    public mutating func reset() {
        count = 0
    }
}
