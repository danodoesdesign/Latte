import Foundation

public enum DisplayControlError: LocalizedError, Sendable {
    case noEspressoDisplay
    case invalidBrightness(Int)
    case invalidDDCReply(String)
    case privateAPIUnavailable(String)
    case mirroredDisplayUnsupported
    case noBuiltInDisplay
    case invalidDisplayGeometry
    case unsupportedActiveDisplayCount(Int)
    case displayConfigurationFailed(Int32)
    case arrangementEnvironmentChanged
    case operationFailed(String, Int32)
    case rotationDidNotApply(expected: Int, actual: Int)
    case rotationRollbackFailed(expected: Int, actual: Int)
    case rotationHelperFailed(String, Int32)
    case rotationHelperInvalidOutput(String)
    case arrangementDidNotApply(expected: DisplayOrigin, actual: DisplayOrigin)
    case arrangementRollbackFailed(expected: DisplayOrigin, actual: DisplayOrigin)
    case placementOverlapsDisplay
    case noAnchorDisplay
    case ambiguousEspressoDisplays(Int)
    case framebufferMappingUnavailable
    case dcpAVServiceUnavailable(port: Int)
    case ioAVServiceCreationFailed

    public var errorDescription: String? {
        switch self {
        case .noEspressoDisplay:
            "No compatible Espresso display is connected over USB-C."
        case let .invalidBrightness(value):
            "Brightness \(value) is outside the supported range."
        case let .invalidDDCReply(reason):
            "The display returned an invalid DDC response: \(reason)"
        case let .privateAPIUnavailable(symbol):
            "The required macOS display interface \(symbol) is unavailable."
        case .mirroredDisplayUnsupported:
            "Rotation and arrangement are disabled while the Espresso display is mirrored."
        case .noBuiltInDisplay:
            "The display the Espresso is positioned against is unavailable."
        case .invalidDisplayGeometry:
            "macOS returned invalid display dimensions."
        case let .unsupportedActiveDisplayCount(count):
            "Arrangement needs the Espresso and at least one other active display, but \(count) is active."
        case let .displayConfigurationFailed(code):
            "macOS could not apply the display arrangement (result \(code)). Exit full screen and try again."
        case .arrangementEnvironmentChanged:
            "The active displays changed while the arrangement was being applied, so no rollback was attempted."
        case let .operationFailed(operation, code):
            "\(operation) failed with system result \(code)."
        case let .rotationDidNotApply(expected, actual):
            "macOS reported rotation \(actual)° after requesting \(expected)°."
        case let .rotationRollbackFailed(expected, actual):
            "Rotation failed and macOS remained at \(actual)° instead of restoring \(expected)°."
        case let .rotationHelperFailed(message, code):
            "The rotation helper failed with result \(code): \(message)"
        case let .rotationHelperInvalidOutput(output):
            "The rotation helper returned an invalid rotation value: \(output)"
        case let .arrangementDidNotApply(expected, actual):
            "macOS placed Espresso at (\(actual.x), \(actual.y)) instead of (\(expected.x), \(expected.y))."
        case let .arrangementRollbackFailed(expected, actual):
            "Arrangement failed and Espresso remained at (\(actual.x), \(actual.y)) instead of restoring (\(expected.x), \(expected.y))."
        case .placementOverlapsDisplay:
            "That position would overlap another display."
        case .noAnchorDisplay:
            "There is no other display to place the Espresso against."
        case let .ambiguousEspressoDisplays(count):
            "Found \(count) Espresso displays and cannot safely choose one."
        case .framebufferMappingUnavailable:
            "macOS did not expose a framebuffer mapping for the Espresso display."
        case let .dcpAVServiceUnavailable(port):
            "macOS did not expose the DCPAV service for Espresso display port \(port)."
        case .ioAVServiceCreationFailed:
            "Could not open the display I/O service. The app must run outside the App Sandbox."
        }
    }
}
