public enum DisplayArrangement: String, CaseIterable, Codable, Identifiable, Sendable {
    case above
    case below
    case left
    case right

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .above:
            "Above"
        case .below:
            "Below"
        case .left:
            "Left"
        case .right:
            "Right"
        }
    }

    public var systemImage: String {
        switch self {
        case .above:
            "arrow.up"
        case .below:
            "arrow.down"
        case .left:
            "arrow.left"
        case .right:
            "arrow.right"
        }
    }
}
