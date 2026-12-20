public struct DisplaySnapshot: Equatable, Sendable {
    public let display: EspressoDisplayInfo
    public let brightness: Int
    public let maximumBrightness: Int
    public let sensorRotation: DisplayRotation?
    public let macOSRotation: DisplayRotation

    public init(
        display: EspressoDisplayInfo,
        brightness: Int,
        maximumBrightness: Int,
        sensorRotation: DisplayRotation?,
        macOSRotation: DisplayRotation
    ) {
        self.display = display
        self.brightness = brightness
        self.maximumBrightness = maximumBrightness
        self.sensorRotation = sensorRotation
        self.macOSRotation = macOSRotation
    }
}
