import Foundation
import LatteCore

public enum AppIdentity {
    public static let name = "Latte"
    public static let bundleIdentifier = "org.example.review.EspressoControl"
    public static let logSubsystem = bundleIdentifier
    /// Folder under Application Support for user-editable files.
    public static let supportDirectoryName = "Latte Review"
}
