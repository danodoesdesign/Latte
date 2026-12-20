import Darwin
import Foundation
import LatteCore

@main
@MainActor
struct LatteTool {
    static func main() async {
        do {
            let arguments = Array(CommandLine.arguments.dropFirst())
            let command = arguments.first ?? "status"
            let controller = EspressoDisplayController(
                rotationService: DisplayRotationService(
                    helperExecutableURL: rotationHelperURL
                )
            )

            switch command {
            case "status":
                printSnapshot(try await controller.connect())
            case "geometry":
                _ = try await controller.connect()
                printGeometry(try await controller.arrangementSnapshot())
            case "arrange":
                guard arguments.count == 2,
                    let arrangement = DisplayArrangement(rawValue: arguments[1])
                else {
                    throw ToolError.usage
                }
                _ = try await controller.connect()
                printGeometry(try await controller.arrange(.centered(arrangement)))
            case "set-brightness":
                guard arguments.count == 2, let value = Int(arguments[1]) else {
                    throw ToolError.usage
                }
                _ = try await controller.connect()
                printSnapshot(try await controller.setBrightness(value))
            case "rotate":
                guard
                    arguments.count == 2,
                    let degrees = Int(arguments[1]),
                    let rotation = DisplayRotation(rawValue: degrees)
                else {
                    throw ToolError.usage
                }
                _ = try await controller.connect()
                printSnapshot(try await controller.setRotation(rotation))
            case "verify-brightness":
                try await verifyBrightness(using: controller)
            case "verify-rotation":
                try await verifyRotation(using: controller)
            case "verify-rotation-arrangement":
                try await verifyRotationArrangement(using: controller)
            default:
                throw ToolError.usage
            }
        } catch {
            FileHandle.standardError.write(Data("LatteTool: \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func verifyBrightness(
        using controller: EspressoDisplayController
    ) async throws {
        let original = try await controller.connect()
        let target =
            original.brightness < original.maximumBrightness
            ? original.brightness + 1
            : max(0, original.brightness - 1)

        do {
            let changed = try await controller.setBrightness(target)
            guard changed.brightness == target else {
                throw ToolError.verification(
                    "expected brightness \(target), read back \(changed.brightness)"
                )
            }
            let restored = try await controller.setBrightness(original.brightness)
            guard restored.brightness == original.brightness else {
                throw ToolError.verification(
                    "brightness restore expected \(original.brightness), read back \(restored.brightness)"
                )
            }
            print("Brightness verified: \(original.brightness) → \(target) → \(restored.brightness)")
        } catch {
            _ = try? await controller.setBrightness(original.brightness)
            throw error
        }
    }

    private static func verifyRotation(
        using controller: EspressoDisplayController
    ) async throws {
        let original = try await controller.connect()
        let target: DisplayRotation =
            original.macOSRotation == .portraitClockwise
            ? .landscape
            : .portraitClockwise

        do {
            let changed = try await controller.setRotation(target)
            guard changed.macOSRotation == target else {
                throw ToolError.verification(
                    "expected rotation \(target.rawValue)°, read back \(changed.macOSRotation.rawValue)°"
                )
            }
            let restored = try await controller.setRotation(original.macOSRotation)
            guard restored.macOSRotation == original.macOSRotation else {
                throw ToolError.verification(
                    "rotation restore expected \(original.macOSRotation.rawValue)°, read back \(restored.macOSRotation.rawValue)°"
                )
            }
            print(
                "Rotation verified: \(original.macOSRotation.rawValue)° → \(target.rawValue)° → \(restored.macOSRotation.rawValue)°"
            )
        } catch {
            _ = try? await controller.setRotation(original.macOSRotation)
            throw error
        }
    }

    private static func verifyRotationArrangement(
        using controller: EspressoDisplayController
    ) async throws {
        let original = try await controller.connect()
        let target: DisplayRotation =
            original.macOSRotation == .portraitClockwise
            ? .landscape
            : .portraitClockwise

        do {
            let changed = try await controller.setRotation(
                target,
                placement: .centered(.above),
                fallbackPlacement: .centered(.above)
            )
            guard changed.macOSRotation == target else {
                throw ToolError.verification(
                    "rotation or above arrangement did not apply at \(target.rawValue)°"
                )
            }

            let restored = try await controller.setRotation(
                original.macOSRotation,
                placement: .centered(.above),
                fallbackPlacement: .centered(.above)
            )
            guard restored.macOSRotation == original.macOSRotation else {
                throw ToolError.verification(
                    "rotation or above arrangement did not restore at \(original.macOSRotation.rawValue)°"
                )
            }

            print(
                "Rotation + arrangement verified: \(original.macOSRotation.rawValue)° above → \(target.rawValue)° above → \(restored.macOSRotation.rawValue)° above"
            )
        } catch {
            _ = try? await controller.setRotation(
                original.macOSRotation,
                placement: .centered(.above),
                fallbackPlacement: .centered(.above)
            )
            throw error
        }
    }

    private static func printSnapshot(_ snapshot: DisplaySnapshot) {
        print("display=\(snapshot.display.name)")
        print("display_id=\(snapshot.display.displayID)")
        print("vendor=0x\(String(snapshot.display.vendorID, radix: 16))")
        print("product=0x\(String(snapshot.display.productID, radix: 16))")
        print("serial=\(snapshot.display.serialNumber)")
        print("brightness=\(snapshot.brightness)/\(snapshot.maximumBrightness)")
        print("sensor_rotation=\(snapshot.sensorRotation?.rawValue.description ?? "unknown")")
        print("macos_rotation=\(snapshot.macOSRotation.rawValue)")
    }

    private static func printGeometry(_ geometry: DisplayGeometrySnapshot) {
        print("arrangement=\(geometry.arrangement?.rawValue ?? "custom")")
        print("placement=\(geometry.placement?.encoded ?? "none")")
        for display in geometry.layout.displays {
            let role = display.kind == .espresso ? "espresso" : (display.isMain ? "main" : display.kind.rawValue)
            print(
                "display id=\(display.id) role=\(role) origin=\(display.frame.origin.x),\(display.frame.origin.y) size=\(display.frame.width)x\(display.frame.height)"
            )
        }
    }

    private static var rotationHelperURL: URL? {
        let executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            .standardizedFileURL
        let url = executableURL.deletingLastPathComponent()
            .appending(path: "EspressoRotationHelper")
        return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
    }
}

private enum ToolError: LocalizedError {
    case usage
    case verification(String)

    var errorDescription: String? {
        switch self {
        case .usage:
            "Usage: LatteTool [status | geometry | arrange above|below|left|right | set-brightness 0...100 | rotate 0|90|180|270 | verify-brightness | verify-rotation | verify-rotation-arrangement]"
        case let .verification(message):
            "Hardware verification failed: \(message)"
        }
    }
}
