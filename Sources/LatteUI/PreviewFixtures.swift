import LatteCore
import SwiftUI

/// The menu's main states, as a stub model with no hardware behind it. Shared
/// by the `#Preview`s and by the RenderPreviews tool that CI uses to
/// screenshot the menu on each supported macOS.
public enum PreviewState: String, CaseIterable, Sendable {
    case connected
    case tray
    case trayCustom
    case workDesk
    case macMini
    case macStudio
    case rotationTray
    case autoRotating
    case arranging
    case settings
    case matching
    case matchingLocked
    case matchingLockedAtStop
    case matchingDisconnected
    case matchingSettings
    case calibratingMaximum
    case calibratingMinimum
    case calibratingMinimumTooBright
    case calibrated
    case clamshell
    case otherModel
    case working
    case error
    case disconnected

    /// Whether the Settings section starts expanded in this state.
    public var settingsExpanded: Bool {
        self == .settings || self == .clamshell || self == .matchingSettings
    }

    /// Which module tray starts open in this state.
    public var expandedModule: ControlModule? {
        switch self {
        case .tray, .trayCustom, .workDesk, .macMini, .macStudio:
            .arrangement
        case .rotationTray:
            .rotation
        default:
            nil
        }
    }
}

public enum PreviewLayouts {
    private static func frame(_ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32) -> DisplayFrame {
        DisplayFrame(origin: DisplayOrigin(x: x, y: y), width: w, height: h)
    }

    static let espressoID: UInt32 = 900

    /// MacBook Pro alone, Espresso centred above.
    public static let laptopPair = DisplayLayout(
        displays: [
            LayoutDisplay(id: 1, frame: frame(0, 0, 1_728, 1_117), kind: .builtIn, isMain: true),
            LayoutDisplay(id: espressoID, frame: frame(-96, -1_080, 1_920, 1_080), kind: .espresso, isMain: false),
        ], espressoID: espressoID)

    /// Two monitors side by side above the laptop, Espresso right of the right one.
    public static let workDesk = DisplayLayout(
        displays: [
            LayoutDisplay(id: 1, frame: frame(0, 0, 1_728, 1_117), kind: .builtIn, isMain: true),
            LayoutDisplay(id: 2, frame: frame(-1_696, -1_440, 2_560, 1_440), kind: .external, isMain: false),
            LayoutDisplay(id: 3, frame: frame(864, -1_440, 2_560, 1_440), kind: .external, isMain: false),
            LayoutDisplay(id: espressoID, frame: frame(3_424, -1_260, 1_920, 1_080), kind: .espresso, isMain: false),
        ], espressoID: espressoID)

    /// A desktop Mac with one main monitor and no built-in display.
    public static let macMini = DisplayLayout(
        displays: [
            LayoutDisplay(id: 2, frame: frame(0, 0, 2_560, 1_440), kind: .external, isMain: true),
            LayoutDisplay(id: espressoID, frame: frame(2_560, 180, 1_920, 1_080), kind: .espresso, isMain: false),
        ], espressoID: espressoID)

    /// A desktop Mac with two monitors side by side.
    public static let macStudio = DisplayLayout(
        displays: [
            LayoutDisplay(id: 2, frame: frame(0, 0, 2_560, 1_440), kind: .external, isMain: true),
            LayoutDisplay(id: 3, frame: frame(2_560, 0, 2_560, 1_440), kind: .external, isMain: false),
            LayoutDisplay(id: espressoID, frame: frame(5_120, 180, 1_920, 1_080), kind: .espresso, isMain: false),
        ], espressoID: espressoID)
}

/// A login item that is never registered, for previews.
private struct PreviewLoginItem: LoginItemManaging {
    var isEnabled: Bool { false }
    func setEnabled(_ isEnabled: Bool) throws {}
}

extension DisplayControlModel {
    /// A model in a given state that never talks to a display and never reads
    /// the user's real preferences.
    public static func preview(_ state: PreviewState) -> DisplayControlModel {
        let suite = "\(AppIdentity.bundleIdentifier).preview"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let model = DisplayControlModel(
            controller: EspressoDisplayController(),
            defaults: defaults,
            loginItem: PreviewLoginItem()
        )
        model.displayName = "eD17P(2023)"
        model.brightness = 68
        model.maximumBrightness = 100
        model.macOSRotation = .landscape
        model.currentPlacement = .centered(.above)
        model.layout = PreviewLayouts.laptopPair
        model.isConnected = true
        model.autoRotateAvailable = true

        switch state {
        case .connected:
            model.sensorRotation = .landscape
            model.autoRotateEnabled = true
        case .tray, .rotationTray:
            break
        case .trayCustom:
            model.currentPlacement = DisplayPlacement(side: .right, offset: 0.15)
        case .workDesk:
            model.layout = PreviewLayouts.workDesk
            model.currentPlacement = PreviewLayouts.workDesk.currentPlacement()
        case .macMini:
            model.layout = PreviewLayouts.macMini
            model.currentPlacement = PreviewLayouts.macMini.currentPlacement()
        case .macStudio:
            model.layout = PreviewLayouts.macStudio
            model.currentPlacement = PreviewLayouts.macStudio.currentPlacement()
        case .autoRotating:
            model.autoRotateEnabled = true
            model.isWorking = true
            model.activity = .autoRotating(.portraitClockwise)
        case .arranging:
            model.isWorking = true
            model.activity = .arranging(.centered(.left))
        case .settings:
            model.autoRotateEnabled = true
            model.shortcuts.isEnabled = true
        case .matching:
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.mainBrightnessPercent = 62
            model.brightnessFollower.matchedMacPercent = 58
            model.brightness = 53
            model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
            model.brightnessFollower.rangeIsCustom = true
        case .matchingLocked:
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.mainBrightnessPercent = 62
            model.brightnessFollower.matchedMacPercent = 62
            model.brightness = 53
            model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
            model.brightnessFollower.rangeIsCustom = true
            model.brightnessFollower.clampsMacToRange = true
            model.brightnessFollower.showsAdvancedEditor = true
        case .matchingLockedAtStop:
            // The lock has parked the Mac on the upper checkpoint, so the knob
            // sits right on a notch and against the striped tail.
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.mainBrightnessPercent = 90
            model.brightnessFollower.matchedMacPercent = 90
            model.brightness = 100
            model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
            model.brightnessFollower.rangeIsCustom = true
            model.brightnessFollower.clampsMacToRange = true
            model.brightnessFollower.showsAdvancedEditor = true
        case .matchingDisconnected:
            // Match on, advanced view, and the display unplugged: the whole
            // editor recedes and nothing in it can be dragged.
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.mainBrightnessPercent = 62
            model.brightnessFollower.matchedMacPercent = 62
            model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
            model.brightnessFollower.rangeIsCustom = true
            model.brightnessFollower.clampsMacToRange = true
            model.brightnessFollower.showsAdvancedEditor = true
            model.isConnected = false
            model.currentPlacement = nil
        case .matchingSettings:
            // Match on with Settings open: the Calibrate display button shows.
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.mainBrightnessPercent = 62
            model.brightnessFollower.matchedMacPercent = 58
            model.brightness = 53
            model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
        case .calibratingMaximum:
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.calibration = .maximum
            model.brightnessFollower.mainBrightnessPercent = 74
            model.brightness = 100
        case .calibratingMinimum:
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.calibration = .minimum
            model.brightnessFollower.mainBrightnessPercent = 35
            model.brightness = 0
        case .calibratingMinimumTooBright:
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.calibration = .minimum
            model.brightnessFollower.mainBrightnessPercent = 89
            model.brightnessFollower.calibrationProblem = "The Mac needs to be dimmer than it was for the maximum."
            model.brightness = 0
        case .calibrated:
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.calibration = .done
            model.brightnessFollower.mainBrightnessPercent = 62
            model.brightnessFollower.range = BrightnessRange(macMinPercent: 28, macMaxPercent: 91)
            model.brightnessFollower.rangeIsCustom = true
            model.brightness = 53
        case .clamshell:
            // Lid closed, the Espresso the only display: Match is on but has
            // nothing to follow, and arrangement has nothing to arrange against.
            model.brightnessFollower.isEnabled = true
            model.brightnessFollower.macDisplayAvailable = false
            model.brightness = 68
            model.arrangementAvailable = false
            model.arrangementNote = "Arrangement needs another display."
            model.currentPlacement = nil
        case .otherModel:
            model.displayName = "eD15T(2022)"
        case .working:
            model.isWorking = true
            model.macOSRotation = .portraitClockwise
            model.currentPlacement = .centered(.left)
        case .error:
            model.autoRotateAvailable = false
            model.errorMessage = "The Espresso display did not answer the DDC request."
            model.arrangementAvailable = false
            model.currentPlacement = nil
            model.arrangementErrorMessage =
                "macOS could not apply the display arrangement (result 1002). Exit full screen and try again."
        case .disconnected:
            model.displayName = "Espresso"
            model.isConnected = false
            model.currentPlacement = nil
        }
        return model
    }
}
