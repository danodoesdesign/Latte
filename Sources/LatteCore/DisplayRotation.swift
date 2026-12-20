public enum DisplayRotation: Int, CaseIterable, Identifiable, Sendable {
    case landscape = 0
    case portraitClockwise = 90
    case landscapeFlipped = 180
    case portraitCounterclockwise = 270

    public var id: Int { rawValue }

    /// Any integer number of degrees folded into 0..<360.
    public static func normalizedDegrees(_ degrees: Int) -> Int {
        ((degrees % 360) + 360) % 360
    }

    public var isPortrait: Bool {
        self == .portraitClockwise || self == .portraitCounterclockwise
    }

    public var title: String {
        switch self {
        case .landscape:
            "Landscape"
        case .portraitClockwise:
            "Portrait 90°"
        case .landscapeFlipped:
            "Landscape 180°"
        case .portraitCounterclockwise:
            "Portrait 270°"
        }
    }
}
