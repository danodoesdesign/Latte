import LatteCore

/// The position the Espresso returns to for each rotation, remembered across
/// launches. Choosing a position saves it for the current rotation.
@MainActor
final class ArrangementDefaults {
    private let preferences: Preferences
    private var placements: [DisplayRotation: DisplayPlacement]

    init(preferences: Preferences) {
        self.preferences = preferences
        placements = Dictionary(
            uniqueKeysWithValues: DisplayRotation.allCases.map { rotation in
                (rotation, preferences.placement(for: rotation) ?? .centered(.above))
            })
    }

    func placement(for rotation: DisplayRotation) -> DisplayPlacement {
        placements[rotation] ?? .centered(.above)
    }

    func save(_ placement: DisplayPlacement, for rotation: DisplayRotation) {
        placements[rotation] = placement
        preferences.set(placement, for: rotation)
    }
}
