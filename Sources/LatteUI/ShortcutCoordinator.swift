import Observation

/// The brightness hotkeys and the range lock's key gate, on top of the
/// system-wide `ShortcutMonitor`, including the Accessibility access dance.
@Observable
@MainActor
final class ShortcutCoordinator {
    var isEnabled: Bool
    var brightnessUp: KeyboardShortcutSpec
    var brightnessDown: KeyboardShortcutSpec
    /// Why the hotkeys are not active, when they are enabled but cannot run.
    var problem: String?

    /// Whether the hotkeys should act; the model turns them off while the
    /// Espresso is following the Mac.
    var hotkeysActive = true
    /// Decides whether a plain brightness key is swallowed, for the range lock.
    var plainBrightnessKeyGate: (@MainActor (Int) -> Bool)?
    /// What a hotkey does: nudge the Espresso up or down.
    var nudge: @MainActor (Double) -> Void = { _ in }

    private let preferences: Preferences
    private let clock: any Clock<Duration>
    private let monitor = ShortcutMonitor()
    private var accessRecheckTask: Task<Void, Never>?

    init(preferences: Preferences, clock: any Clock<Duration>) {
        self.preferences = preferences
        self.clock = clock
        isEnabled = preferences.bool(.globalShortcutsEnabled)
        brightnessUp =
            preferences.string(.brightnessUpShortcut)
            .flatMap(KeyboardShortcutSpec.init(encoded:)) ?? .defaultBrightnessUp
        brightnessDown =
            preferences.string(.brightnessDownShortcut)
            .flatMap(KeyboardShortcutSpec.init(encoded:)) ?? .defaultBrightnessDown
    }

    var isTrusted: Bool {
        monitor.isTrusted
    }

    func setEnabled(_ isEnabled: Bool) {
        self.isEnabled = isEnabled
        preferences.set(isEnabled, for: .globalShortcutsEnabled)
        if isEnabled {
            requestAccessIfNeeded()
        }
        update()
    }

    func setBrightnessUp(_ shortcut: KeyboardShortcutSpec) {
        brightnessUp = shortcut
        preferences.set(shortcut.encoded, for: .brightnessUpShortcut)
        update()
    }

    func setBrightnessDown(_ shortcut: KeyboardShortcutSpec) {
        brightnessDown = shortcut
        preferences.set(shortcut.encoded, for: .brightnessDownShortcut)
        update()
    }

    /// While the recorder listens, the global tap must not swallow the keys
    /// being recorded.
    func setRecording(_ isRecording: Bool) {
        monitor.isSuspended = isRecording
    }

    /// Shows the system prompt only when access is missing; the prompt also
    /// creates the Accessibility entry the first time.
    func requestAccessIfNeeded() {
        if !monitor.isTrusted {
            monitor.requestAccess()
        }
    }

    func stop() {
        accessRecheckTask?.cancel()
        accessRecheckTask = nil
        monitor.stop()
        monitor.plainBrightnessKeyGate = nil
    }

    /// Starts or stops the monitor to match the current settings.
    func update() {
        accessRecheckTask?.cancel()
        accessRecheckTask = nil
        let wantsHotkeys = isEnabled && hotkeysActive
        let wantsRangeLock = plainBrightnessKeyGate != nil
        guard wantsHotkeys || wantsRangeLock else {
            monitor.stop()
            monitor.plainBrightnessKeyGate = nil
            problem = nil
            return
        }
        monitor.plainBrightnessKeyGate = plainBrightnessKeyGate
        let hotkeyBindings: [(KeyboardShortcutSpec, @MainActor () -> Void)] = [
            (brightnessUp, { [weak self] in self?.nudge(1) }),
            (brightnessDown, { [weak self] in self?.nudge(-1) }),
        ]
        let bindings = wantsHotkeys ? hotkeyBindings : []
        monitor.stop()
        switch monitor.start(bindings: bindings) {
        case .running:
            problem = nil
        case .needsAccessibilityAccess:
            problem =
                "Latte needs Accessibility access to see the keys while other apps are active. Turn Latte on under Privacy & Security › Accessibility; if it is already on, remove it and add it again."
            scheduleAccessRecheck()
        case .failed(let reason):
            problem = reason
            scheduleAccessRecheck()
        }
    }

    /// Polls for the grant while the user is in System Settings, so the
    /// hotkeys start working the moment access is given.
    private func scheduleAccessRecheck() {
        let clock = clock
        accessRecheckTask = Task { [weak self] in
            for _ in 0..<150 {
                try? await clock.sleep(for: .seconds(2))
                guard let self, !Task.isCancelled else { return }
                if monitor.isTrusted {
                    update()
                    return
                }
            }
        }
    }
}
