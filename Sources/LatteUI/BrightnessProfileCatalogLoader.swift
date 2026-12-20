import Foundation
import LatteCore
import OSLog

/// Load optional local profiles. Without one, use the full brightness range.
enum BrightnessProfileCatalogLoader {
    static func load() -> BrightnessProfileCatalog {
        let logger = Logger(subsystem: AppIdentity.logSubsystem, category: "profiles")
        var catalog = BrightnessProfileCatalog.empty
        if let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            let userURL = support.appending(path: "\(AppIdentity.supportDirectoryName)/BrightnessProfiles.json")
            if FileManager.default.fileExists(atPath: userURL.path) {
                do {
                    catalog = catalog.merging(try BrightnessProfileCatalog.load(from: userURL))
                } catch {
                    logger.error(
                        "User BrightnessProfiles.json was ignored: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
        return catalog
    }
}
