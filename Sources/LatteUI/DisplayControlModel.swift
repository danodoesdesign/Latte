import AppKit
import LatteCore
import OSLog
import Observation

/// The menu's view model: connection state, the display's brightness,
/// rotation, and arrangement, and the simple settings. Brightness matching,
/// hotkeys, arrangement defaults, reconnection, and operation serialisation
/// live in their own objects, owned here.
@Observable
@MainActor
public final class DisplayControlModel {
    public static let shared = DisplayControlModel()

    // MARK: Display state

    var brightness = 0.0
    var maximumBrightness = 100.0
    /// The product name once a display has been seen; "Espresso" before then.
    var displayName = "Espresso"
    var macOSRotation = DisplayRotation.landscape
    var sensorRotation: DisplayRotation?
    /// Where the Espresso currently sits against the other displays, or `nil`
    /// when it is not flush against one.
    var currentPlacement: DisplayPlacement?
    /// Every active display from the last geometry snapshot, for the canvas.
    var layout: DisplayLayout?
    var arrangementAvailable = true
    /// A fault while arranging, shown in red.
    var arrangementErrorMessage: String?
    /// Why arrangement is unavailable right now, shown quietly: a state such
    /// as the Espresso being the only display, not a fault.
    var arrangementNote: String?
    var autoRotateAvailable = false
    var isConnected = false {
        didSet {
            // A connection spends the reveal: from here the setting rules again.
            if isConnected {
                isRevealedWhileDisconnected = false
            } else {
                brightnessFollower.cancelCalibration()
            }
        }
    }
    /// The item was asked for while no display is connected, by reopening
    /// the app or by turning the "only while connected" setting on. It stays
    /// until the display next connects and disconnects.
    public private(set) var isRevealedWhileDisconnected = false
    var errorMessage: String?

    // MARK: Settings kept here

    var keepArrangementAfterRotation: Bool
    var autoRotateEnabled: Bool
    var launchAtLoginEnabled = false
    var menuBarSymbol: MenuBarSymbol
    var showOnlyWhenConnected: Bool

    // MARK: Collaborators

    let gate: OperationGate
    let brightnessFollower: BrightnessFollower
    let shortcuts: ShortcutCoordinator
    let reconnect: ReconnectWatcher

    private let controller: any DisplayControlling
    private let preferences: Preferences
    private let loginItem: any LoginItemManaging
    private let clock: any Clock<Duration>
    private let arrangementDefaults: ArrangementDefaults
    private let logger = Logger(subsystem: AppIdentity.logSubsystem, category: "display")
    private var pollingTask: Task<Void, Never>?
    private var started = false
    private var confirmedBrightness = 0.0
    private var pendingBrightnessCommit: Task<Void, Never>?
    private var sensorDebounce = SensorDebounce(requiredReadings: 2)
    private var pollFailures = FailureStreak(tolerance: 3)
    private var profileResolvedFor: String?

    static let defaultMenuBarSymbol = "display"
    static let presetMenuBarSymbols = ["display", "cup.and.saucer.fill", "mug.fill", "rectangle.portrait.rotate"]

    // MARK: Derived state

    /// The preset the display is on, or `nil` for a custom position.
    var currentArrangement: DisplayArrangement? {
        currentPlacement?.arrangement
    }

    /// The name printed on the display, falling back to the EDID name.
    var productName: String {
        EspressoDisplayModelName.marketingName(forEDIDName: displayName) ?? displayName
    }

    /// Only the Espresso 17 Pro has been verified end to end; other models get
    /// a note offering a display report.
    var isUnverifiedModel: Bool {
        isConnected && !displayName.lowercased().hasPrefix("ed17p")
    }

    /// The symbol drawn in the menu bar; errors override the user's choice.
    public var statusSymbol: MenuBarSymbol {
        errorMessage == nil ? menuBarSymbol : .name("exclamationmark.triangle")
    }

    /// Whether the menu-bar item is shown at all, honouring the
    /// "only while connected" preference and a reveal while disconnected.
    public var isMenuBarItemVisible: Bool {
        !showOnlyWhenConnected || isConnected || isRevealedWhileDisconnected
    }

    /// The way back when the item is hidden: opening Latte while it is
    /// already running (Finder, Spotlight, Launchpad, `open -a Latte`) shows
    /// the item until the display next disconnects.
    public func revealMenuBarItem() {
        guard !isConnected, showOnlyWhenConnected else { return }
        logger.notice("Reopened while hidden; showing the menu bar item until the next disconnect")
        isRevealedWhileDisconnected = true
    }

    var statusText: String {
        if let errorMessage {
            errorMessage
        } else if isConnected {
            "Connected"
        } else {
            "Not connected"
        }
    }

    /// Forwarded from the gate so views read one object.
    var isWorking: Bool {
        get { gate.isWorking }
        set { gate.isWorking = newValue }
    }

    var isPolling: Bool {
        get { gate.isPolling }
        set { gate.isPolling = newValue }
    }

    var activity: DisplayActivity? {
        get { gate.activity }
        set { gate.activity = newValue }
    }

    // MARK: Lifecycle

    init(
        controller: (any DisplayControlling)? = nil,
        defaults: UserDefaults = .standard,
        macBrightness: any MacBrightnessSource = BuiltInDisplayBrightnessSource(),
        loginItem: any LoginItemManaging = SMAppServiceLoginItem(),
        clock: any Clock<Duration> = ContinuousClock()
    ) {
        self.controller =
            controller
            ?? EspressoDisplayController(
                rotationService: DisplayRotationService(helperExecutableURL: Self.rotationHelperURL)
            )
        self.loginItem = loginItem
        self.clock = clock
        let preferences = Preferences(defaults: defaults)
        self.preferences = preferences
        let gate = OperationGate(clock: clock)
        self.gate = gate
        arrangementDefaults = ArrangementDefaults(preferences: preferences)
        brightnessFollower = BrightnessFollower(
            preferences: preferences,
            macBrightness: macBrightness,
            clock: clock,
            gate: gate,
            catalog: BrightnessProfileCatalogLoader.load()
        )
        shortcuts = ShortcutCoordinator(preferences: preferences, clock: clock)
        keepArrangementAfterRotation = preferences.bool(.keepArrangementAfterRotation, default: true)
        autoRotateEnabled = preferences.bool(.autoRotateEnabled)
        menuBarSymbol =
            preferences.string(.menuBarSymbol).flatMap(MenuBarSymbol.init(encoded:))
            ?? .name(Self.defaultMenuBarSymbol)
        showOnlyWhenConnected = preferences.bool(.showOnlyWhenConnected)
        launchAtLoginEnabled = loginItem.isEnabled

        reconnect = ReconnectWatcher(clock: clock)
        reconnect.refresh = { [weak self] in await self?.refresh() }
        reconnect.isBusy = { [weak self] in self?.isWorking ?? false }
        reconnect.isConnected = { [weak self] in self?.isConnected ?? false }
        brightnessFollower.delegate = self
        brightnessFollower.macDisplayPresent = { MacBacklitDisplay.builtInIsOnline() }
        shortcuts.nudge = { [weak self] direction in self?.nudgeBrightness(direction) }
        // Configure the coordinator's modes now; the event tap itself only
        // starts in start(), never for a model that is just being shown.
        syncShortcutModes(start: false)
    }

    public func start() async {
        guard !started else { return }
        started = true
        logger.notice("Starting display controller; auto-rotate=\(self.autoRotateEnabled)")
        reconnect.start()
        shortcuts.update()
        await refresh()
        brightnessFollower.restart()
        let clock = clock
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await clock.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                await self?.pollOrientation()
            }
        }
    }

    public func stop() {
        pollingTask?.cancel()
        pollingTask = nil
        reconnect.stop()
        shortcuts.stop()
        brightnessFollower.stop()
        started = false
    }

    /// Called when the user ⌘-drags the item out of the menu bar. A menu-bar-only
    /// app has no other window, so it quits like the system extras do.
    public func menuBarItemWasRemoved() {
        logger.notice("Menu bar item removed by the user; quitting")
        quit()
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }

    // MARK: Connection

    func refresh() async {
        sensorDebounce.reset()
        await perform(.refreshing, disconnectOnFailure: true) {
            let snapshot = try await controller.refresh()
            apply(snapshot)
            logger.notice(
                "Connected to \(snapshot.display.name, privacy: .public); brightness=\(snapshot.brightness); sensor=\(snapshot.sensorRotation?.rawValue ?? -1); rotation=\(snapshot.macOSRotation.rawValue)"
            )
        }

        guard isConnected else { return }
        await refreshArrangementSnapshot()
        guard keepArrangementAfterRotation, arrangementAvailable else { return }
        let placement = arrangementDefaults.placement(for: macOSRotation)
        if currentPlacement != placement {
            await arrange(placement, saveAsDefault: false)
        }
    }

    // MARK: Brightness

    /// Jumps straight to a fraction of the range and writes it.
    func setBrightness(fraction: Double) {
        guard canAdjustBrightness else { return }
        brightness = (min(max(fraction, 0), 1) * maximumBrightness).rounded()
        scheduleBrightnessCommit(after: .zero)
    }

    /// Steps brightness by a tenth of the range. Repeated calls adjust the
    /// value immediately and write it once they stop, so a burst of key
    /// presses or clicks is one DDC write.
    func nudgeBrightness(_ direction: Double) {
        guard canAdjustBrightness else { return }
        let stepSize = (maximumBrightness / 10).rounded()
        let target = (brightness + direction * stepSize).rounded()
        brightness = min(max(target, 0), maximumBrightness)
        scheduleBrightnessCommit(after: .milliseconds(350))
    }

    /// Writes the slider's value to the display.
    func commitBrightness() async {
        guard !brightnessFollower.isActive else { return }
        let requestedValue = Int(brightness.rounded())
        await perform(.brightness) {
            let snapshot = try await controller.setBrightness(requestedValue)
            apply(snapshot)
        }
        if errorMessage != nil {
            brightness = confirmedBrightness
        }
    }

    private var canAdjustBrightness: Bool {
        isConnected && !brightnessFollower.isActive
    }

    /// Writes once the value has been still for `delay`, waiting out any
    /// operation in progress rather than dropping the write.
    private func scheduleBrightnessCommit(after delay: Duration) {
        pendingBrightnessCommit?.cancel()
        let clock = clock
        pendingBrightnessCommit = Task { [weak self] in
            if delay > .zero {
                try? await clock.sleep(for: delay)
            }
            guard let self, !Task.isCancelled else { return }
            for _ in 0..<100 {
                while isWorking {
                    try? await clock.sleep(for: .milliseconds(50))
                    guard !Task.isCancelled else { return }
                }
                let requested = brightness
                await commitBrightness()
                if errorMessage != nil || brightness == requested {
                    break
                }
            }
            pendingBrightnessCommit = nil
        }
    }

    // MARK: Rotation and arrangement

    func rotate(to rotation: DisplayRotation) async {
        sensorDebounce.reset()
        await perform(.rotating(rotation, arranges: keepArrangementAfterRotation)) {
            try await rotateAndMaintainArrangement(rotation)
        }
    }

    /// Moves the Espresso to a placement. By default the placement also becomes
    /// what "Keep arrangement after rotation" restores for the current rotation.
    func arrange(_ placement: DisplayPlacement, saveAsDefault: Bool = true) async {
        if saveAsDefault {
            arrangementDefaults.save(placement, for: macOSRotation)
        }
        await gate.perform(.arranging(placement)) {
            do {
                let geometry = try await controller.arrange(placement)
                apply(geometry)
                arrangementAvailable = true
                arrangementErrorMessage = nil
                arrangementNote = nil
                logger.notice(
                    "Arranged Espresso \(placement.encoded, privacy: .public) at (\(geometry.espressoFrame.origin.x), \(geometry.espressoFrame.origin.y))"
                )
            } catch {
                recordArrangementError(error)
            }
        }
    }

    private func refreshArrangementSnapshot() async {
        await gate.perform(.refreshing) {
            do {
                apply(try await controller.arrangementSnapshot())
                arrangementAvailable = true
                arrangementErrorMessage = nil
                arrangementNote = nil
            } catch {
                recordArrangementError(error)
            }
        }
    }

    private func rotateAndMaintainArrangement(_ rotation: DisplayRotation) async throws {
        if keepArrangementAfterRotation {
            let placement = arrangementDefaults.placement(for: rotation)
            let snapshot = try await controller.setRotation(
                rotation,
                placement: placement,
                fallbackPlacement: currentPlacement
            )
            apply(snapshot)
            currentPlacement = placement
            arrangementAvailable = true
            arrangementErrorMessage = nil
            arrangementNote = nil
            // The helper verified the origin; re-read geometry so the canvas
            // has the post-rotation frame size.
            if let geometry = try? await controller.arrangementSnapshot() {
                apply(geometry)
            }
        } else {
            apply(try await controller.setRotation(rotation))
            do {
                apply(try await controller.arrangementSnapshot())
                arrangementAvailable = true
                arrangementErrorMessage = nil
                arrangementNote = nil
            } catch {
                recordArrangementError(error)
            }
        }
    }

    // MARK: Auto-rotation

    /// One sensor poll. Internal so tests can drive the debounce directly.
    func pollOrientation() async {
        guard autoRotateEnabled else { return }
        var target: DisplayRotation?
        let polled = await gate.poll { [self] in
            target = await readOrientationTarget()
        }
        guard polled, let target else { return }

        // A manual operation may have started while the sensor was being read.
        await gate.perform(.autoRotating(target), queued: false) {
            do {
                logger.notice("Auto-rotating display to \(target.rawValue)°")
                try await rotateAndMaintainArrangement(target)
                errorMessage = nil
            } catch {
                logger.error(
                    "Automatic rotation or arrangement failed: \(error.localizedDescription, privacy: .public)")
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Reads the sensor and macOS rotation; returns a rotation to apply only
    /// once the policy and the debounce both agree.
    private func readOrientationTarget() async -> DisplayRotation? {
        let orientation: DisplayRotation?
        let currentRotation: DisplayRotation
        do {
            orientation = try await controller.readSensorRotation()
            currentRotation = try await controller.readMacOSRotation()
        } catch DisplayControlError.noEspressoDisplay {
            displayWentAway()
            return nil
        } catch {
            sensorDebounce.reset()
            let tolerated = !pollFailures.fail()
            logger.error(
                "Orientation poll failed (\(self.pollFailures.count) in a row): \(error.localizedDescription, privacy: .public)"
            )
            if !tolerated {
                autoRotateAvailable = false
                errorMessage = error.localizedDescription
            }
            return nil
        }
        pollFailures.reset()
        sensorRotation = orientation
        if currentRotation != macOSRotation, let geometry = try? await controller.arrangementSnapshot() {
            apply(geometry)
        }
        macOSRotation = currentRotation
        autoRotateAvailable = orientation != nil

        guard let orientation,
            let target = AutoRotationPolicy.rotation(forSensor: orientation, current: currentRotation)
        else {
            sensorDebounce.reset()
            errorMessage = nil
            return nil
        }
        guard sensorDebounce.register(target) else {
            logger.notice(
                "Sensor reports \(orientation.rawValue)° while macOS is at \(currentRotation.rawValue)°; waiting for a matching reading before rotating to \(target.rawValue)°"
            )
            return nil
        }
        return target
    }

    // MARK: Settings

    func setKeepArrangementAfterRotation(_ isEnabled: Bool) {
        keepArrangementAfterRotation = isEnabled
        preferences.set(isEnabled, for: .keepArrangementAfterRotation)
        guard isEnabled, isConnected else { return }
        Task {
            await arrange(arrangementDefaults.placement(for: macOSRotation), saveAsDefault: false)
        }
    }

    func setAutoRotateEnabled(_ isEnabled: Bool) {
        autoRotateEnabled = isEnabled
        preferences.set(isEnabled, for: .autoRotateEnabled)
        sensorDebounce.reset()
        if isEnabled {
            Task {
                await pollOrientation()
            }
        }
    }

    /// Accepts an SF Symbol name or a symbol glyph pasted from the SF Symbols
    /// app; returns `false` when the input is neither.
    @discardableResult
    func setMenuBarSymbol(from input: String) -> Bool {
        guard let symbol = MenuBarSymbol(userInput: input) else { return false }
        menuBarSymbol = symbol
        preferences.set(symbol.encoded, for: .menuBarSymbol)
        return true
    }

    func setShowOnlyWhenConnected(_ isEnabled: Bool) {
        showOnlyWhenConnected = isEnabled
        preferences.set(isEnabled, for: .showOnlyWhenConnected)
        // Turned on while disconnected, the item must not vanish under the
        // pointer: keep it until the display next connects and disconnects.
        isRevealedWhileDisconnected = isEnabled && !isConnected
    }

    func setLaunchAtLoginEnabled(_ isEnabled: Bool) {
        do {
            try loginItem.setEnabled(isEnabled)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        launchAtLoginEnabled = loginItem.isEnabled
    }

    /// Match Apple brightness and the hotkeys are mutually exclusive: turning
    /// one on turns the other off.
    func setMatchMainBrightness(_ isEnabled: Bool) {
        if isEnabled, shortcuts.isEnabled {
            shortcuts.isEnabled = false
            preferences.set(false, for: .globalShortcutsEnabled)
        }
        pendingBrightnessCommit?.cancel()
        brightnessFollower.setEnabled(isEnabled)
        syncShortcutModes()
    }

    func setGlobalShortcutsEnabled(_ isEnabled: Bool) {
        if isEnabled, brightnessFollower.isEnabled {
            brightnessFollower.setEnabled(false)
        }
        shortcuts.setEnabled(isEnabled)
        syncShortcutModes()
    }

    func setClampMainBrightnessToRange(_ isEnabled: Bool) {
        brightnessFollower.setClampsMacToRange(isEnabled)
        if isEnabled {
            shortcuts.requestAccessIfNeeded()
        }
        syncShortcutModes()
    }

    /// Tells the shortcut coordinator which of its two jobs apply right now.
    private func syncShortcutModes(start: Bool = true) {
        shortcuts.hotkeysActive = !brightnessFollower.isEnabled
        if brightnessFollower.isEnabled, brightnessFollower.clampsMacToRange {
            shortcuts.plainBrightnessKeyGate = { [weak self] mediaKey in
                self?.brightnessFollower.shouldSwallowPlainBrightnessKey(mediaKey) ?? false
            }
        } else {
            shortcuts.plainBrightnessKeyGate = nil
        }
        if start {
            shortcuts.update()
        }
    }

    // MARK: Snapshots

    /// Runs an operation through the gate and records its outcome.
    private func perform(
        _ activity: DisplayActivity,
        disconnectOnFailure: Bool = false,
        _ operation: () async throws -> Void
    ) async {
        await gate.perform(activity) {
            do {
                try await operation()
                errorMessage = nil
                isConnected = true
            } catch DisplayControlError.noEspressoDisplay {
                displayWentAway()
            } catch {
                logger.error("Display operation failed: \(error.localizedDescription, privacy: .public)")
                errorMessage = error.localizedDescription
                if disconnectOnFailure {
                    isConnected = false
                }
            }
        }
    }

    /// No display is a state, not a fault: the header says "Not connected" in
    /// the quiet style and the menu bar icon stays the chosen one, as in
    /// Popover. Real failures with a display present still show as errors.
    private func displayWentAway() {
        if isConnected || errorMessage != nil {
            logger.notice("No Espresso display connected")
        }
        isConnected = false
        errorMessage = nil
        arrangementErrorMessage = nil
        arrangementNote = nil
        pollFailures.reset()
        sensorDebounce.reset()
    }

    private func apply(_ snapshot: DisplaySnapshot) {
        if profileResolvedFor != snapshot.display.name {
            displayName = snapshot.display.name
            brightnessFollower.resolveProfile(edidName: displayName)
            profileResolvedFor = displayName
        }
        pollFailures.reset()
        confirmedBrightness = Double(snapshot.brightness)
        // A pending nudge owns the slider value until it is written.
        if pendingBrightnessCommit == nil || pendingBrightnessCommit?.isCancelled == true {
            brightness = confirmedBrightness
        }
        maximumBrightness = Double(snapshot.maximumBrightness)
        sensorRotation = snapshot.sensorRotation
        autoRotateAvailable = snapshot.sensorRotation != nil
        macOSRotation = snapshot.macOSRotation
        isConnected = true
    }

    private func apply(_ geometry: DisplayGeometrySnapshot) {
        currentPlacement = geometry.placement
        layout = geometry.layout
    }

    /// Arrangement being impossible in the current setup is a state and gets
    /// a quiet note; anything else is a fault and gets the red message.
    private func recordArrangementError(_ error: Error) {
        let note: String? =
            switch error as? DisplayControlError {
            case .unsupportedActiveDisplayCount, .noAnchorDisplay, .noBuiltInDisplay:
                "Arrangement needs another display."
            case .mirroredDisplayUnsupported:
                "Arrangement is unavailable while mirroring."
            default:
                nil
            }
        if let note {
            arrangementAvailable = false
            arrangementNote = note
            arrangementErrorMessage = nil
            logger.notice("Arrangement unavailable: \(error.localizedDescription, privacy: .public)")
        } else {
            arrangementAvailable = true
            arrangementNote = nil
            arrangementErrorMessage = error.localizedDescription
            logger.error("Arrangement operation failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static var rotationHelperURL: URL? {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return nil }
        return Bundle.main.bundleURL.appending(path: "Contents/Helpers/EspressoRotationHelper")
    }
}

extension DisplayControlModel: BrightnessFollowerDelegate {
    var followerMaximumBrightness: Double? {
        isConnected ? maximumBrightness : nil
    }

    func followerWriteBrightness(_ value: Int) async throws {
        try await controller.writeBrightness(value)
    }

    func followerDidWriteBrightness(_ value: Int) {
        brightness = Double(value)
        confirmedBrightness = brightness
    }
}
