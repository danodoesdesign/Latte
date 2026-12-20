import CoreGraphics

public actor EspressoDisplayController {
    private let ddc: AppleSiliconDDC
    private let rotationService: DisplayRotationService
    private let arrangementService: DisplayArrangementService
    private var display: EspressoDisplayInfo?

    public init(
        ddc: AppleSiliconDDC = AppleSiliconDDC(),
        rotationService: DisplayRotationService = DisplayRotationService(),
        arrangementService: DisplayArrangementService = DisplayArrangementService()
    ) {
        self.ddc = ddc
        self.rotationService = rotationService
        self.arrangementService = arrangementService
    }

    public func connect() async throws -> DisplaySnapshot {
        let connectedDisplay = try await ddc.connect()
        display = connectedDisplay
        return try await snapshot(for: connectedDisplay)
    }

    public func refresh() async throws -> DisplaySnapshot {
        guard let display else {
            return try await connect()
        }

        do {
            return try await snapshot(for: display)
        } catch {
            self.display = nil
            throw error
        }
    }

    public func readSensorRotation() async throws -> DisplayRotation? {
        do {
            if display == nil {
                display = try await ddc.connect()
            }

            let value = try await ddc.readVCP(VCPCode.orientation)
            return value.orientation
        } catch {
            display = nil
            await ddc.disconnect()
            throw error
        }
    }

    public func readMacOSRotation() async throws -> DisplayRotation {
        guard let display else {
            throw DisplayControlError.noEspressoDisplay
        }
        guard CGDisplayIsOnline(display.displayID) != 0 else {
            self.display = nil
            await ddc.disconnect()
            throw DisplayControlError.noEspressoDisplay
        }
        return try await rotationService.currentRotation(displayID: display.displayID)
    }

    public func arrangementSnapshot() async throws -> DisplayGeometrySnapshot {
        guard let display else {
            throw DisplayControlError.noEspressoDisplay
        }
        return try await arrangementService.snapshot(targetDisplayID: display.displayID)
    }

    @discardableResult
    public func arrange(
        _ placement: DisplayPlacement
    ) async throws -> DisplayGeometrySnapshot {
        guard let display else {
            throw DisplayControlError.noEspressoDisplay
        }
        return try await arrangementService.apply(
            placement,
            targetDisplayID: display.displayID
        )
    }

    /// Writes brightness without reading the display back afterwards. Used by
    /// brightness matching, where the value is written often and the caller
    /// already knows what it asked for.
    public func writeBrightness(_ value: Int) async throws {
        guard display != nil else {
            throw DisplayControlError.noEspressoDisplay
        }
        guard (0...100).contains(value) else {
            throw DisplayControlError.invalidBrightness(value)
        }
        try await ddc.writeVCP(VCPCode.brightness, value: UInt16(value))
    }

    public func setBrightness(_ value: Int) async throws -> DisplaySnapshot {
        guard let display else {
            throw DisplayControlError.noEspressoDisplay
        }
        guard (0...100).contains(value) else {
            throw DisplayControlError.invalidBrightness(value)
        }

        try await ddc.writeVCP(VCPCode.brightness, value: UInt16(value))
        return try await snapshot(for: display)
    }

    public func setRotation(_ rotation: DisplayRotation) async throws -> DisplaySnapshot {
        guard let display else {
            throw DisplayControlError.noEspressoDisplay
        }

        try await rotationService.setRotation(rotation, displayID: display.displayID)
        return try await snapshot(for: display, knownRotation: rotation)
    }

    public func setRotation(
        _ rotation: DisplayRotation,
        placement: DisplayPlacement,
        fallbackPlacement: DisplayPlacement? = nil
    ) async throws -> DisplaySnapshot {
        guard let display else {
            throw DisplayControlError.noEspressoDisplay
        }

        try await rotationService.setRotation(
            rotation,
            displayID: display.displayID,
            finalPlacement: placement,
            fallbackPlacement: fallbackPlacement
        )
        if !rotationService.usesHelperProcess {
            _ = try await arrangementService.apply(
                placement,
                targetDisplayID: display.displayID
            )
        }
        return try await snapshot(for: display, knownRotation: rotation)
    }

    private func snapshot(
        for display: EspressoDisplayInfo,
        knownRotation: DisplayRotation? = nil
    ) async throws -> DisplaySnapshot {
        let rotation: DisplayRotation
        if let knownRotation {
            rotation = knownRotation
        } else {
            rotation = try await rotationService.currentRotation(
                displayID: display.displayID
            )
        }
        let brightness = try await ddc.readVCP(VCPCode.brightness)
        let orientation = try? await ddc.readVCP(VCPCode.orientation)

        return DisplaySnapshot(
            display: display,
            brightness: Int(brightness.currentValue),
            maximumBrightness: max(1, Int(brightness.maximumValue)),
            sensorRotation: orientation?.orientation,
            macOSRotation: rotation
        )
    }
}
