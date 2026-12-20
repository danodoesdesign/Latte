import LatteCore

extension DisplayRotation {
    /// Menu icon: an outlined rectangle for 0°/90°, filled for the flipped pair.
    var systemImage: String {
        switch self {
        case .landscape:
            "rectangle"
        case .portraitClockwise:
            "rectangle.portrait"
        case .landscapeFlipped:
            "rectangle.fill"
        case .portraitCounterclockwise:
            "rectangle.portrait.fill"
        }
    }
}
