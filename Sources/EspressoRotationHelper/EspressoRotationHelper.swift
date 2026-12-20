import CoreGraphics
import Darwin
import Foundation
import LatteCore

@main
@MainActor
struct EspressoRotationHelper {
    static func main() async {
        do {
            let arguments = Array(CommandLine.arguments.dropFirst())
            guard let command = arguments.first else {
                throw HelperError.usage
            }

            switch command {
            case "rotation":
                guard arguments.count == 2,
                    let displayID = UInt32(arguments[1])
                else {
                    throw HelperError.usage
                }
                let rotation = try await DisplayRotationService().currentRotation(
                    displayID: displayID
                )
                print(rotation.rawValue)
            case "rotate":
                guard arguments.count == 3,
                    let displayID = UInt32(arguments[1]),
                    let degrees = Int(arguments[2]),
                    let rotation = DisplayRotation(rawValue: degrees)
                else {
                    throw HelperError.usage
                }
                try await DisplayRotationService().setRotation(
                    rotation,
                    displayID: displayID
                )
            case "arrange":
                guard arguments.count == 3,
                    let displayID = UInt32(arguments[1])
                else {
                    throw HelperError.usage
                }
                if arguments[2] == "stage" {
                    _ = try await DisplayArrangementService().applyStaging(targetDisplayID: displayID)
                } else if let placement = DisplayPlacement(encoded: arguments[2]) {
                    _ = try await DisplayArrangementService().apply(
                        placement,
                        targetDisplayID: displayID
                    )
                } else {
                    throw HelperError.usage
                }
            default:
                throw HelperError.usage
            }
        } catch {
            FileHandle.standardError.write(
                Data("EspressoRotationHelper: \(error.localizedDescription)\n".utf8)
            )
            exit(EXIT_FAILURE)
        }
    }
}

private enum HelperError: LocalizedError {
    case usage

    var errorDescription: String? {
        "Usage: EspressoRotationHelper rotation <display-id> | rotate <display-id> <0|90|180|270> | arrange <display-id> <stage|above|below|left|right[@offset][#anchor-id]>"
    }
}
