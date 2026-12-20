/// Maps the EDID product name Espresso Displays program into their panels
/// (for example `eD17P(2023)`) to the name printed on the box.
///
/// Confirmed names so far: `eD17P(2023)` (17 Pro), `eD15T(2022)` (15 Touch),
/// `eD15(2024)` (Display 15). Espresso's support site also lists the codes
/// `ed13T`, `ed13NT`, `ed13`, `ed15T`, and `ed15`. The year in parentheses is
/// the design year and is dropped from the name.
public enum EspressoDisplayModelName {
    /// Returns `nil` when the name does not follow Espresso's `eD<size><variant>` scheme.
    public static func marketingName(forEDIDName name: String) -> String? {
        let pattern = /^\s*eD(?<size>\d{2})(?<variant>[A-Za-z]*)(?:\s*\(\d{4}\))?\s*$/.ignoresCase()
        guard let match = name.wholeMatch(of: pattern) else { return nil }
        let variant = String(match.variant).uppercased()
        let suffix: String
        switch variant {
        case "":
            suffix = ""
        case "NT":
            suffix = ""
        case "P":
            suffix = " Pro"
        case "T":
            suffix = " Touch"
        default:
            // A variant Latte does not know yet still gets a readable name.
            suffix = " \(variant)"
        }
        return "Espresso \(match.size)\(suffix)"
    }
}
