import Foundation
import LatteCore

/// Latte's persisted settings, with every UserDefaults key in one place. The
/// key strings are part of the installed contract and must not change.
@MainActor
final class Preferences {
    enum Key: String {
        case autoRotateEnabled
        case keepArrangementAfterRotation
        case menuBarSymbol = "menuBarSymbolName"
        case showOnlyWhenConnected
        case globalShortcutsEnabled
        case matchMainBrightness
        case clampMainBrightnessToRange
        case advancedBrightnessEditor
        case brightnessUpShortcut
        case brightnessDownShortcut
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func bool(_ key: Key, default fallback: Bool = false) -> Bool {
        defaults.object(forKey: key.rawValue) as? Bool ?? fallback
    }

    func set(_ value: Bool, for key: Key) {
        defaults.set(value, forKey: key.rawValue)
    }

    func string(_ key: Key) -> String? {
        defaults.string(forKey: key.rawValue)
    }

    func set(_ value: String, for key: Key) {
        defaults.set(value, forKey: key.rawValue)
    }

    // MARK: Per-rotation arrangement defaults

    func placement(for rotation: DisplayRotation) -> DisplayPlacement? {
        defaults.string(forKey: Self.arrangementDefaultKey(for: rotation))
            .flatMap(DisplayPlacement.init(encoded:))
    }

    func set(_ placement: DisplayPlacement, for rotation: DisplayRotation) {
        defaults.set(placement.encoded, forKey: Self.arrangementDefaultKey(for: rotation))
    }

    private static func arrangementDefaultKey(for rotation: DisplayRotation) -> String {
        "arrangementDefault.\(rotation.rawValue)"
    }

    // MARK: Per-pair brightness range

    func brightnessRange(forPairKey key: String) -> BrightnessRange? {
        defaults.string(forKey: key).flatMap(BrightnessRange.init(encoded:))
    }

    func set(_ range: BrightnessRange?, forPairKey key: String) {
        if let range {
            defaults.set(range.encoded, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    static func brightnessRangeKey(macID: String, espressoID: String) -> String {
        "brightnessRange.\(macID).\(espressoID)"
    }
}
