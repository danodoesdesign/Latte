import Observation

/// Serialises display operations. A user-initiated or automatic operation
/// holds `isWorking`; a background sensor read or brightness follower step
/// holds only `isPolling`, so it never shows the loading state. An operation
/// waits for an in-flight poll to finish, and a poll never starts while an
/// operation is running, so a failing poll cannot disconnect the controller
/// underneath a rotation or arrangement.
///
/// Operations asked for while one is running are not refused: they wait
/// their turn and run in the order they were asked for, so the menu never
/// needs to grey its controls out while the display is busy.
@Observable
@MainActor
final class OperationGate {
    var isWorking = false
    var isPolling = false
    /// What the current operation is, for the header status text and for
    /// dimming the menu during lengthy display changes.
    var activity: DisplayActivity?

    private let clock: any Clock<Duration>
    /// Operations waiting for the one in progress, first asked for first.
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(clock: any Clock<Duration>) {
        self.clock = clock
    }

    /// Waits for any short background read to finish.
    func awaitIdlePoll() async {
        while isPolling {
            try? await clock.sleep(for: .milliseconds(50))
        }
    }

    /// Runs an operation exclusively. While another operation holds the gate
    /// a queued request waits for it and any earlier requests, then runs; an
    /// unqueued one (automatic work such as auto-rotate) returns `false`
    /// without running, so it cannot pile up behind what the user asked for.
    @discardableResult
    func perform(
        _ activity: DisplayActivity,
        queued: Bool = true,
        _ operation: () async throws -> Void
    ) async rethrows -> Bool {
        await awaitIdlePoll()
        if isWorking {
            guard queued else { return false }
            await withCheckedContinuation { waiters.append($0) }
        }
        isWorking = true
        self.activity = activity
        defer {
            self.activity = nil
            if waiters.isEmpty {
                isWorking = false
            } else {
                // Hand the gate straight to the next in line; it stays held.
                waiters.removeFirst().resume()
            }
        }
        try await operation()
        return true
    }

    /// Runs a background read. Returns `false` without running it when an
    /// operation or another poll is in progress.
    @discardableResult
    func poll(_ operation: () async -> Void) async -> Bool {
        guard !isWorking, !isPolling else { return false }
        isPolling = true
        defer { isPolling = false }
        await operation()
        return true
    }
}
