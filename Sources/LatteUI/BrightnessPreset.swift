import Foundation

/// The brightness levels offered when right-clicking a sun.
enum BrightnessPreset: CaseIterable, Identifiable {
    case lowest
    case quarter
    case half
    case threeQuarters
    case highest

    var id: Self { self }

    var fraction: Double {
        switch self {
        case .lowest: 0
        case .quarter: 0.25
        case .half: 0.5
        case .threeQuarters: 0.75
        case .highest: 1
        }
    }

    var title: String {
        switch self {
        case .lowest: "Lowest"
        case .quarter: "25%"
        case .half: "50%"
        case .threeQuarters: "75%"
        case .highest: "Highest"
        }
    }

    var systemImage: String {
        switch self {
        case .lowest: "sun.min"
        case .quarter: "sun.min"
        case .half: "sun.max"
        case .threeQuarters: "sun.max"
        case .highest: "sun.max.fill"
        }
    }
}
