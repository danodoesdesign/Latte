/// The slice of the Mac display's brightness scale that the Espresso can
/// actually reproduce. Below `macMinPercent` the Espresso sits at its dimmest;
/// above `macMaxPercent` it sits at its brightest; in between it follows
/// linearly. Both are percentages of the Mac's own slider.
public struct BrightnessRange: Hashable, Codable, Sendable {
    public var macMinPercent: Double
    public var macMaxPercent: Double

    /// The smallest span the two checkpoints may be dragged to.
    public static let minimumSpan: Double = 5

    public init(macMinPercent: Double, macMaxPercent: Double) {
        let lower = min(max(macMinPercent.isFinite ? macMinPercent : 0, 0), 100 - Self.minimumSpan)
        let upper = min(max(macMaxPercent.isFinite ? macMaxPercent : 100, lower + Self.minimumSpan), 100)
        self.macMinPercent = lower
        self.macMaxPercent = upper
    }

    public static let full = BrightnessRange(macMinPercent: 0, macMaxPercent: 100)

    /// A range from two by-eye readings, rounded to whole percents, or `nil`
    /// when the minimum is not at least `minimumSpan` below the maximum.
    /// Unlike `init`, nothing is coerced: a bad reading is refused, not bent.
    public static func calibrated(macMinPercent: Double, macMaxPercent: Double) -> BrightnessRange? {
        let lower = macMinPercent.rounded()
        let upper = macMaxPercent.rounded()
        guard lower.isFinite, upper.isFinite, lower >= 0, upper <= 100, lower + minimumSpan <= upper else {
            return nil
        }
        return BrightnessRange(macMinPercent: lower, macMaxPercent: upper)
    }

    /// Where the Espresso should sit, 0...1, for a Mac brightness percentage.
    public func espressoFraction(forMacPercent percent: Double) -> Double {
        let span = macMaxPercent - macMinPercent
        guard span > 0 else { return percent >= macMaxPercent ? 1 : 0 }
        return min(max((percent - macMinPercent) / span, 0), 1)
    }

    /// The Mac percentage a given Espresso level corresponds to, for drawing.
    public func macPercent(forEspressoFraction fraction: Double) -> Double {
        macMinPercent + min(max(fraction, 0), 1) * (macMaxPercent - macMinPercent)
    }

    /// The range with its lower checkpoint moved, keeping the minimum span.
    public func settingMin(_ percent: Double) -> BrightnessRange {
        BrightnessRange(
            macMinPercent: min(percent.rounded(), macMaxPercent - Self.minimumSpan),
            macMaxPercent: macMaxPercent
        )
    }

    /// The range with its upper checkpoint moved, keeping the minimum span.
    public func settingMax(_ percent: Double) -> BrightnessRange {
        BrightnessRange(
            macMinPercent: macMinPercent,
            macMaxPercent: max(percent.rounded(), macMinPercent + Self.minimumSpan)
        )
    }

    /// `"30,85"` for UserDefaults.
    public var encoded: String {
        "\(macMinPercent),\(macMaxPercent)"
    }

    public init?(encoded: String) {
        let parts = encoded.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 2 else { return nil }
        self.init(macMinPercent: parts[0], macMaxPercent: parts[1])
    }
}
