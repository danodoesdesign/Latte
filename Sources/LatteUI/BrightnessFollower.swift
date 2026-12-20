import AppKit
import CoreGraphics
import Foundation
import LatteCore
import OSLog
import Observation

/// What the follower needs from the display it drives.
@MainActor
protocol BrightnessFollowerDelegate: AnyObject {
    /// The Espresso's brightness range, or `nil` while it is not connected.
    var followerMaximumBrightness: Double? { get }
    func followerWriteBrightness(_ value: Int) async throws
    func followerDidWriteBrightness(_ value: Int)
}

/// The step Calibrate display is on. `nil` when not calibrating.
enum BrightnessCalibrationStep: Equatable, Sendable {
    /// The Espresso is pinned at its brightest; the user matches the Mac to it.
    case maximum
    /// The Espresso is pinned at its dimmest; the user matches the Mac to it.
    case minimum
    /// Both checkpoints saved; the confirmation shows briefly.
    case done
}

/// Match Apple brightness: the Espresso follows the Mac's own backlight
/// through a per-pair `BrightnessRange`, and the range lock can hold the Mac
/// itself between the checkpoints. Calibrate display sets those checkpoints
/// by eye, with the Espresso pinned at each end while the user matches the Mac.
@Observable
@MainActor
final class BrightnessFollower {
    var isEnabled: Bool
    /// Keep the Mac's own backlight between the checkpoints, even from its keys.
    var clampsMacToRange: Bool
    /// Advanced view shows the Espresso's own range bar under the Mac bar.
    var showsAdvancedEditor: Bool
    /// The Mac display's last read brightness in percent, while following.
    var mainBrightnessPercent: Int?
    /// The Mac percentage the Espresso was last actually written for.
    var matchedMacPercent: Int?
    var problem: String?
    /// Whether the Mac has a display whose backlight can be read. With the
    /// lid closed and nothing but the Espresso attached there is none, and
    /// matching pauses rather than failing; it resumes when one returns.
    var macDisplayAvailable = true
    /// Whether the follower is driving the Espresso right now.
    var isActive: Bool {
        isEnabled && macDisplayAvailable
    }
    /// Whether the Mac's built-in panel is online. A failed read then is a
    /// fault; without it there may simply be no backlight to read, as with
    /// the lid closed on a third-party monitor. Set by the model; tests
    /// override it.
    var macDisplayPresent: @MainActor () -> Bool = { true }
    /// The slice of the Mac's scale the Espresso follows, for this Mac and panel.
    var range: BrightnessRange = .full
    var rangeIsCustom = false

    weak var delegate: (any BrightnessFollowerDelegate)?

    // MARK: Calibration state

    /// Where Calibrate display is up to. Settable so previews can show a step.
    var calibration: BrightnessCalibrationStep?
    /// Why the last save was refused, said quietly.
    var calibrationProblem: String?
    /// Whether the Espresso is pinned for a by-eye match right now. The
    /// follower keeps reading the Mac meanwhile but neither clamps it nor
    /// writes the Espresso.
    var isCalibrating: Bool {
        calibration == .maximum || calibration == .minimum
    }
    /// A pin write is on its way to the Espresso; Save waits for it.
    private(set) var calibrationWriteInFlight = false
    private var macPercentBeforeCalibration: Double?
    private var calibratedMaxPercent: Int?

    private let preferences: Preferences
    private let macBrightness: any MacBrightnessSource
    private let clock: any Clock<Duration>
    private let gate: OperationGate
    private let catalog: BrightnessProfileCatalog
    private let logger = Logger(subsystem: AppIdentity.logSubsystem, category: "brightness")
    private var task: Task<Void, Never>?
    private var lastMatchedTarget: Int?
    private var previousMacReading: Int?
    private var rangeKey: String?
    private var defaultRange: BrightnessRange = .full

    /// How often the Mac display is read. Short enough for the range lock to
    /// catch a key press before the Mac has moved far past a checkpoint.
    static let interval: Duration = .milliseconds(200)

    init(
        preferences: Preferences,
        macBrightness: any MacBrightnessSource,
        clock: any Clock<Duration>,
        gate: OperationGate,
        catalog: BrightnessProfileCatalog
    ) {
        self.preferences = preferences
        self.macBrightness = macBrightness
        self.clock = clock
        self.gate = gate
        self.catalog = catalog
        isEnabled = preferences.bool(.matchMainBrightness)
        clampsMacToRange = preferences.bool(.clampMainBrightnessToRange)
        showsAdvancedEditor = preferences.bool(.advancedBrightnessEditor)
    }

    // MARK: Settings

    func setEnabled(_ isEnabled: Bool) {
        self.isEnabled = isEnabled
        preferences.set(isEnabled, for: .matchMainBrightness)
        restart()
    }

    func setClampsMacToRange(_ isEnabled: Bool) {
        clampsMacToRange = isEnabled
        preferences.set(isEnabled, for: .clampMainBrightnessToRange)
        previousMacReading = nil
    }

    func setShowsAdvancedEditor(_ isEnabled: Bool) {
        showsAdvancedEditor = isEnabled
        preferences.set(isEnabled, for: .advancedBrightnessEditor)
    }

    func setRange(_ newRange: BrightnessRange) {
        range = newRange
        rangeIsCustom = true
        if let rangeKey {
            preferences.set(newRange, forPairKey: rangeKey)
        }
        lastMatchedTarget = nil
    }

    func resetRange() {
        if let rangeKey {
            preferences.set(nil, forPairKey: rangeKey)
        }
        range = defaultRange
        rangeIsCustom = false
        lastMatchedTarget = nil
    }

    /// Finds the catalogue entries for the main display and the connected
    /// panel, derives their checkpoints, then applies the user's saved
    /// adjustment for that combination if there is one.
    func resolveProfile(edidName: String) {
        // A different panel must not inherit a calibration begun on another.
        cancelCalibration()
        let mainID = MacBacklitDisplay.displayID()
        let mac = catalog.macDisplay(
            modelIdentifier: MacModelIdentifier.current,
            productName: Self.productName(ofDisplay: mainID),
            pixelWidth: CGDisplayPixelsWide(mainID),
            pixelHeight: CGDisplayPixelsHigh(mainID),
            isBuiltIn: CGDisplayIsBuiltin(mainID) != 0
        )
        let espresso = catalog.espressoDisplay(edidName: edidName)
        defaultRange = catalog.defaultRange(mac: mac, espresso: espresso)
        let key = Preferences.brightnessRangeKey(
            macID: mac?.id ?? MacModelIdentifier.current ?? "mac",
            espressoID: espresso?.id ?? edidName
        )
        rangeKey = key
        if let stored = preferences.brightnessRange(forPairKey: key) {
            range = stored
            rangeIsCustom = true
        } else {
            range = defaultRange
            rangeIsCustom = false
        }
        lastMatchedTarget = nil
    }

    /// The name macOS shows for a display, such as `Studio Display`.
    private static func productName(ofDisplay displayID: CGDirectDisplayID) -> String? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return NSScreen.screens.first { screen in
            (screen.deviceDescription[key] as? CGDirectDisplayID) == displayID
        }?.localizedName
    }

    // MARK: Driving the Mac

    /// Moves the Mac's own backlight, as the keyboard keys would, so the
    /// mapping can be tried from inside the menu.
    func setMainBrightness(percent: Double) {
        let percent = clampedMacPercent(percent)
        do {
            try macBrightness.write(percent / 100)
            mainBrightnessPercent = Int(percent.rounded())
            problem = nil
        } catch {
            problem = "Can't set the Mac display's brightness. \(error.localizedDescription)"
        }
    }

    /// A plain brightness key that would push the Mac past a checkpoint is
    /// swallowed; anything else passes through to macOS.
    func shouldSwallowPlainBrightnessKey(_ mediaKey: Int) -> Bool {
        guard isActive, clampsMacToRange, !isCalibrating else { return false }
        let current: Double
        do {
            current = try macBrightness.read() * 100
        } catch {
            logger.error("Range lock could not read the Mac display: \(error.localizedDescription, privacy: .public)")
            return false
        }
        if mediaKey == KeyboardShortcutSpec.brightnessUpMediaKey {
            return current >= range.macMaxPercent - 0.5
        }
        if mediaKey == KeyboardShortcutSpec.brightnessDownMediaKey {
            return current <= range.macMinPercent + 0.5
        }
        return false
    }

    private func clampedMacPercent(_ percent: Double) -> Double {
        // While calibrating the user must be able to take the Mac anywhere.
        guard clampsMacToRange, !isCalibrating else { return percent }
        return min(max(percent, range.macMinPercent), range.macMaxPercent)
    }

    // MARK: Calibrating

    /// Starts Calibrate display: remembers where the Mac is, pins the
    /// Espresso at its brightest, and waits for the user to match and save.
    func beginCalibration() async {
        guard isActive, calibration == nil, let maximum = delegate?.followerMaximumBrightness else { return }
        macPercentBeforeCalibration =
            (try? macBrightness.read()).map { $0 * 100 } ?? mainBrightnessPercent.map(Double.init)
        calibrationProblem = nil
        guard await pin(Int(maximum.rounded())) else { return }
        calibration = .maximum
        logger.notice("Calibration started; Espresso pinned at its brightest")
    }

    /// Saves the step in progress: the Mac's own reading, not the slider's,
    /// becomes the checkpoint. After the second save the range is stored,
    /// the Mac goes back to where it was, and the confirmation shows briefly.
    func saveCalibrationStep() async {
        switch calibration {
        case .maximum:
            guard let percent = readMacPercentForCalibration() else { return }
            calibratedMaxPercent = percent
            guard await pin(0) else { return }
            calibration = .minimum
            logger.notice("Calibration maximum saved at \(percent)%; Espresso pinned at its dimmest")
        case .minimum:
            guard let percent = readMacPercentForCalibration(), let maximum = calibratedMaxPercent else { return }
            guard
                let calibrated = BrightnessRange.calibrated(
                    macMinPercent: Double(percent), macMaxPercent: Double(maximum))
            else {
                calibrationProblem = "The Mac needs to be dimmer than it was for the maximum."
                return
            }
            calibrationProblem = nil
            setRange(calibrated)
            restoreMac()
            calibration = .done
            logger.notice(
                "Calibrated: Espresso follows the Mac between \(calibrated.macMinPercent)% and \(calibrated.macMaxPercent)%"
            )
            try? await clock.sleep(for: .seconds(1.2))
            finishCalibration()
        case .done, nil:
            return
        }
    }

    /// Ends calibration without saving. The Mac goes back to where it was
    /// and the next tick re-drives the Espresso from the unchanged range.
    func cancelCalibration() {
        guard calibration != nil else { return }
        logger.notice("Calibration cancelled")
        restoreMac()
        calibration = nil
        calibrationProblem = nil
        calibratedMaxPercent = nil
        lastMatchedTarget = nil
    }

    /// Dismisses the confirmation and returns the menu to normal.
    func finishCalibration() {
        guard calibration == .done else { return }
        calibration = nil
        calibratedMaxPercent = nil
    }

    private func readMacPercentForCalibration() -> Int? {
        do {
            return Int((try macBrightness.read() * 100).rounded())
        } catch {
            if macDisplayPresent() {
                problem = "Can't read the Mac display's brightness. \(error.localizedDescription)"
            } else {
                cancelCalibration()
            }
            return nil
        }
    }

    /// Writes the Espresso directly, waiting its turn behind any operation
    /// in progress rather than being skipped as a poll would be.
    private func pin(_ value: Int) async -> Bool {
        guard !calibrationWriteInFlight, let delegate else { return false }
        calibrationWriteInFlight = true
        defer { calibrationWriteInFlight = false }
        var succeeded = false
        await gate.perform(.brightness) {
            do {
                try await delegate.followerWriteBrightness(value)
                delegate.followerDidWriteBrightness(value)
                lastMatchedTarget = nil
                succeeded = true
            } catch {
                logger.error("Calibration write failed: \(error.localizedDescription, privacy: .public)")
                problem = error.localizedDescription
            }
        }
        return succeeded
    }

    private func restoreMac() {
        guard let percent = macPercentBeforeCalibration else { return }
        macPercentBeforeCalibration = nil
        try? macBrightness.write(percent / 100)
        mainBrightnessPercent = Int(percent.rounded())
        previousMacReading = nil
    }

    // MARK: Following

    func restart() {
        stop()
        cancelCalibration()
        problem = nil
        macDisplayAvailable = true
        mainBrightnessPercent = nil
        matchedMacPercent = nil
        lastMatchedTarget = nil
        previousMacReading = nil
        guard isEnabled else { return }
        let clock = clock
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await clock.sleep(for: Self.interval)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// One follower step: read the Mac display, hold it within the range if
    /// locked, and if the mapped Espresso target moved, write it. Runs as a
    /// poll, without the loading state, and never during an operation.
    func tick() async {
        guard isEnabled else { return }
        var percent: Int
        do {
            percent = Int((try macBrightness.read() * 100).rounded())
            problem = nil
            if !macDisplayAvailable {
                logger.notice("Mac display is back; matching resumes")
                macDisplayAvailable = true
            }
        } catch {
            guard macDisplayPresent() else {
                // Lid closed, or the Espresso is the only display: nothing to
                // follow. Not a fault; the menu says "No display found".
                if macDisplayAvailable {
                    logger.notice("No Mac display to follow; matching paused")
                }
                macDisplayAvailable = false
                problem = nil
                mainBrightnessPercent = nil
                lastMatchedTarget = nil
                cancelCalibration()
                return
            }
            problem = "Can't read the Mac display's brightness. \(error.localizedDescription)"
            return
        }
        if isCalibrating {
            // The user is matching by eye: keep the reading live for the
            // slider, but neither clamp the Mac nor write the Espresso.
            mainBrightnessPercent = percent
            return
        }
        let allowed = Int(clampedMacPercent(Double(percent)).rounded())
        let settled = previousMacReading == percent
        previousMacReading = percent
        if allowed != percent {
            // macOS animates a key press over several steps; wait until the
            // ramp has settled, then bring the Mac back in one move.
            guard settled else { return }
            do {
                try macBrightness.write(Double(allowed) / 100)
                percent = allowed
            } catch {
                problem = "Can't keep the Mac display within the range. \(error.localizedDescription)"
            }
        }
        mainBrightnessPercent = percent

        guard let delegate, let maximum = delegate.followerMaximumBrightness else { return }
        let target = Int((range.espressoFraction(forMacPercent: Double(percent)) * maximum).rounded())
        guard target != lastMatchedTarget else { return }
        let macPercent = percent
        await gate.poll { [self] in
            do {
                try await delegate.followerWriteBrightness(target)
                delegate.followerDidWriteBrightness(target)
                lastMatchedTarget = target
                matchedMacPercent = macPercent
                logger.notice("Matched Espresso brightness to the Mac display: \(macPercent)% → \(target)")
            } catch {
                logger.error("Matching brightness failed: \(error.localizedDescription, privacy: .public)")
                problem = error.localizedDescription
            }
        }
    }
}
