import AppKit
import OSLog

/// Re-runs display discovery when a display is attached or removed, so the
/// menu-bar item can hide and reappear with the Espresso. Rotation changes
/// screen geometry too, so only a change in the number of screens counts.
@MainActor
final class ReconnectWatcher {
    private let clock: any Clock<Duration>
    /// Set by the owner once it exists; a refresh runs after each screen change.
    var refresh: @MainActor () async -> Void = {}
    var isBusy: @MainActor () -> Bool = { false }
    var isConnected: @MainActor () -> Bool = { false }
    private let logger = Logger(subsystem: AppIdentity.logSubsystem, category: "reconnect")
    private var observer: (any NSObjectProtocol)?
    private(set) var screenCount = NSScreen.screens.count
    /// The pending refresh, exposed so tests can await it.
    private(set) var task: Task<Void, Never>?

    init(clock: any Clock<Duration>) {
        self.clock = clock
    }

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screensChanged(count: NSScreen.screens.count)
            }
        }
    }

    func stop() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
        task?.cancel()
        task = nil
    }

    /// Schedules a refresh when the number of screens changes. Internal so
    /// tests can simulate a display being attached or removed.
    func screensChanged(count: Int) {
        guard count != screenCount else { return }
        screenCount = count
        logger.notice("Screen count changed to \(count); scheduling reconnect")
        task?.cancel()
        let clock = clock
        task = Task { [weak self] in
            // The Espresso's DDC path is not always ready the moment macOS
            // reports the screen, so retry a few times with growing delays.
            for attempt in 1...5 {
                try? await clock.sleep(for: .seconds(1.5 * Double(attempt)))
                guard let self, !Task.isCancelled else { return }
                while isBusy() {
                    try? await clock.sleep(for: .milliseconds(500))
                    guard !Task.isCancelled else { return }
                }
                await refresh()
                if isConnected() || screenCount < 2 {
                    return
                }
            }
        }
    }
}
