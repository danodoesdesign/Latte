import LatteCore

/// The operation currently holding `DisplayControlModel.isWorking`.
enum DisplayActivity: Equatable {
    case refreshing
    case brightness
    case rotating(DisplayRotation, arranges: Bool)
    case autoRotating(DisplayRotation)
    case arranging(DisplayPlacement)

    /// Shown beside the connection state while the operation runs. Quick
    /// operations such as brightness only show the spinner.
    var statusText: String? {
        switch self {
        case .refreshing:
            "Refreshing"
        case .brightness:
            nil
        case .rotating(let rotation, let arranges):
            arranges ? "Rotating and arranging to \(rotation.title)" : "Rotating to \(rotation.title)"
        case .autoRotating(let rotation):
            "Auto-rotating to \(rotation.title)"
        case .arranging(let placement):
            placement.isCentered ? "Changing arrangement to \(placement.side.title)" : "Moving the display"
        }
    }

    /// Whether the header shows a spinner at all. Brightness writes are too
    /// quick to be worth one.
    var showsIndicator: Bool {
        self != .brightness
    }
}
