import LatteCore

/// The Mac's own display backlight, read and written as 0...1.
protocol MacBrightnessSource: Sendable {
    func read() throws -> Double
    func write(_ brightness: Double) throws
}

/// The real backlight, through DisplayServices, on the built-in panel while
/// it is online and otherwise on the main display.
struct BuiltInDisplayBrightnessSource: MacBrightnessSource {
    func read() throws -> Double {
        try BuiltInDisplayBrightness.read(displayID: MacBacklitDisplay.displayID())
    }

    func write(_ brightness: Double) throws {
        try BuiltInDisplayBrightness.write(brightness, displayID: MacBacklitDisplay.displayID())
    }
}
