import CoreGraphics
import Darwin
import Foundation

/// Applies display rotation through SkyLight's private rotation entry point.
///
/// There is no public macOS API for setting a display's rotation. The private
/// function is resolved at runtime so an incompatible macOS release fails with
/// a user-visible error instead of creating a hard linker dependency.
@MainActor
public final class DisplayRotationService {
    private typealias SetDisplayRotation =
        @convention(c) (
            CGDirectDisplayID,
            Int32
        ) -> Int32

    private static let skyLightPath =
        "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"

    private let verificationTimeout: Duration
    private let pollInterval: Duration
    private let helperExecutableURL: URL?

    public nonisolated init(
        verificationTimeout: Duration = .seconds(10),
        pollInterval: Duration = .milliseconds(100),
        helperExecutableURL: URL? = nil
    ) {
        self.verificationTimeout = verificationTimeout
        self.pollInterval = pollInterval
        self.helperExecutableURL = helperExecutableURL
    }

    /// Whether rotation operations are isolated in the bundled helper process.
    public nonisolated var usesHelperProcess: Bool {
        helperExecutableURL != nil
    }

    /// Returns the clockwise rotation currently reported by CoreGraphics.
    public func currentRotation(
        displayID: CGDirectDisplayID
    ) async throws -> DisplayRotation {
        if let helperExecutableURL {
            let output = try await Self.runHelper(
                executableURL: helperExecutableURL,
                arguments: ["rotation", String(displayID)]
            )
            guard let degrees = Int(output),
                let rotation = DisplayRotation(rawValue: degrees)
            else {
                throw DisplayControlError.rotationHelperInvalidOutput(output)
            }
            return rotation
        }

        let degrees = reportedDegrees(displayID: displayID)
        guard let rotation = DisplayRotation(rawValue: degrees) else {
            throw DisplayControlError.operationFailed(
                "CGDisplayRotation returned unsupported angle",
                Int32(degrees)
            )
        }
        return rotation
    }

    /// Returns whether the private rotation function exists on this macOS
    /// version. This checks availability only and does not alter display state.
    /// Sets and verifies a display rotation.
    ///
    /// The WindowServer update is asynchronous. If the requested orientation
    /// is not observable before the timeout, the service requests the original
    /// orientation as a best-effort rollback before reporting failure.
    public func setRotation(
        _ rotation: DisplayRotation,
        displayID: CGDirectDisplayID,
        finalPlacement: DisplayPlacement? = nil,
        fallbackPlacement: DisplayPlacement? = nil
    ) async throws {
        guard CGDisplayIsOnline(displayID) != 0 else {
            throw DisplayControlError.noEspressoDisplay
        }
        guard CGDisplayIsInMirrorSet(displayID) == 0 else {
            throw DisplayControlError.mirroredDisplayUnsupported
        }

        if let helperExecutableURL {
            let currentRotation = try await currentRotation(displayID: displayID)
            if currentRotation == rotation {
                if let finalPlacement {
                    _ = try await Self.runHelper(
                        executableURL: helperExecutableURL,
                        arguments: [
                            "arrange",
                            String(displayID),
                            finalPlacement.encoded,
                        ]
                    )
                }
                return
            }

            do {
                if finalPlacement != nil {
                    _ = try await Self.runHelper(
                        executableURL: helperExecutableURL,
                        // "stage" resolves to the centred Right preset for a
                        // laptop-plus-Espresso pair, and to the nearest clear
                        // spot on the right of larger layouts.
                        arguments: ["arrange", String(displayID), "stage"]
                    )
                    try await Task.sleep(for: .seconds(5))
                }
                _ = try await Self.runHelper(
                    executableURL: helperExecutableURL,
                    arguments: ["rotate", String(displayID), String(rotation.rawValue)]
                )
                if let finalPlacement {
                    _ = try await Self.runHelper(
                        executableURL: helperExecutableURL,
                        arguments: [
                            "arrange",
                            String(displayID),
                            finalPlacement.encoded,
                        ]
                    )
                }
            } catch {
                if let fallbackPlacement {
                    _ = try? await Self.runHelper(
                        executableURL: helperExecutableURL,
                        arguments: [
                            "arrange",
                            String(displayID),
                            fallbackPlacement.encoded,
                        ]
                    )
                }
                throw error
            }
            return
        }

        let originalDegrees = reportedDegrees(displayID: displayID)
        guard originalDegrees != rotation.rawValue else { return }

        let setter = try resolveSetDisplayRotation()
        let result = setter(displayID, Int32(rotation.rawValue))
        guard result == 0 else {
            throw DisplayControlError.operationFailed(
                Self.setDisplayRotationSymbol.name,
                result
            )
        }

        if try await waitForRotation(rotation.rawValue, displayID: displayID) {
            return
        }

        let actualDegrees = reportedDegrees(displayID: displayID)

        if DisplayRotation(rawValue: originalDegrees) != nil,
            CGDisplayIsOnline(displayID) != 0
        {
            let rollbackResult = setter(displayID, Int32(originalDegrees))
            guard rollbackResult == 0 else {
                throw DisplayControlError.rotationRollbackFailed(
                    expected: originalDegrees,
                    actual: reportedDegrees(displayID: displayID)
                )
            }
            guard
                try await waitForRotation(
                    originalDegrees,
                    displayID: displayID
                )
            else {
                throw DisplayControlError.rotationRollbackFailed(
                    expected: originalDegrees,
                    actual: reportedDegrees(displayID: displayID)
                )
            }
        }

        throw DisplayControlError.rotationDidNotApply(
            expected: rotation.rawValue,
            actual: actualDegrees
        )
    }

    private func resolveSetDisplayRotation() throws -> SetDisplayRotation {
        try Self.setDisplayRotationSymbol.resolve()
    }

    private static let setDisplayRotationSymbol = PrivateSymbol<SetDisplayRotation>(
        frameworkPath: PrivateFrameworks.skyLight,
        name: "SLSSetDisplayRotation"
    )

    private func waitForRotation(
        _ expectedDegrees: Int,
        displayID: CGDirectDisplayID
    ) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: verificationTimeout)

        while clock.now < deadline {
            if reportedDegrees(displayID: displayID) == expectedDegrees {
                return true
            }
            try await Task.sleep(for: pollInterval)
        }

        return reportedDegrees(displayID: displayID) == expectedDegrees
    }

    private func reportedDegrees(displayID: CGDirectDisplayID) -> Int {
        DisplayRotation.normalizedDegrees(Int(CGDisplayRotation(displayID).rounded()))
    }

    private nonisolated static func runHelper(
        executableURL: URL,
        arguments: [String]
    ) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let outputPipe = Pipe()
            let errorPipe = Pipe()
            process.executableURL = executableURL
            process.arguments = arguments
            process.standardOutput = outputPipe
            process.standardError = errorPipe
            process.terminationHandler = { completedProcess in
                let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(decoding: outputData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let message = String(decoding: errorData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if completedProcess.terminationStatus == 0 {
                    continuation.resume(returning: output)
                } else {
                    continuation.resume(
                        throwing: DisplayControlError.rotationHelperFailed(
                            message,
                            completedProcess.terminationStatus
                        )
                    )
                }
            }

            do {
                try process.run()
                try? outputPipe.fileHandleForWriting.close()
                try? errorPipe.fileHandleForWriting.close()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
            }
        }
    }
}
