/// Decides whether an orientation-sensor reading should rotate the display.
///
/// Espresso documents auto-rotation as landscape ↔ portrait only, and the
/// panel has been observed reporting the "180°" sensor value while sitting
/// upright at 0°. So a landscape reading never flips a landscape display; it
/// only brings a portrait display back to 0°.
public enum AutoRotationPolicy {
    public static func rotation(
        forSensor sensor: DisplayRotation,
        current: DisplayRotation
    ) -> DisplayRotation? {
        if sensor.isPortrait {
            return sensor == current ? nil : sensor
        }
        return current.isPortrait ? .landscape : nil
    }
}
