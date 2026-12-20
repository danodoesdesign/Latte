import CoreGraphics
import Darwin

/// Reads and sets a display's backlight through the private DisplayServices
/// framework, which is how macOS itself drives the built-in display.
public enum BuiltInDisplayBrightness {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let getBrightness = PrivateSymbol<GetBrightness>(
        frameworkPath: PrivateFrameworks.displayServices,
        name: "DisplayServicesGetBrightness"
    )
    private static let setBrightness = PrivateSymbol<SetBrightness>(
        frameworkPath: PrivateFrameworks.displayServices,
        name: "DisplayServicesSetBrightness"
    )

    /// The display's brightness from 0 (backlight off) to 1.
    public static func read(displayID: CGDirectDisplayID = CGMainDisplayID()) throws -> Double {
        var value: Float = 0
        let result = try getBrightness.resolve()(displayID, &value)
        guard result == 0 else {
            throw DisplayControlError.operationFailed("DisplayServicesGetBrightness", result)
        }
        guard value.isFinite else {
            throw DisplayControlError.operationFailed("DisplayServicesGetBrightness", -1)
        }
        return Double(min(max(value, 0), 1))
    }

    /// Sets the display's brightness from 0 to 1, the same way the keyboard keys do.
    public static func write(_ brightness: Double, displayID: CGDirectDisplayID = CGMainDisplayID()) throws {
        let result = try setBrightness.resolve()(displayID, Float(min(max(brightness, 0), 1)))
        guard result == 0 else {
            throw DisplayControlError.operationFailed("DisplayServicesSetBrightness", result)
        }
    }
}
