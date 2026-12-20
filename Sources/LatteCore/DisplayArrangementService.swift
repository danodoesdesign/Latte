import CoreGraphics

/// Places the Espresso display flush against another display using
/// CoreGraphics' public display-configuration transaction API. macOS pins
/// the main display at the origin, so when the Espresso is the main display
/// every other display is moved by the opposite amount instead, which lands
/// the Espresso in the same place relative to them.
@MainActor
public final class DisplayArrangementService {
    private let persistence: CGConfigureOption
    private let verificationTimeout: Duration
    private let pollInterval: Duration

    public nonisolated init(
        persistence: CGConfigureOption = .forSession,
        verificationTimeout: Duration = .seconds(2),
        pollInterval: Duration = .milliseconds(50)
    ) {
        self.persistence = persistence
        self.verificationTimeout = verificationTimeout
        self.pollInterval = pollInterval
    }

    public func snapshot(
        targetDisplayID: CGDirectDisplayID
    ) throws -> DisplayGeometrySnapshot {
        let activeDisplayIDs = try activeDisplayIDs()
        guard activeDisplayIDs.count >= 2 else {
            throw DisplayControlError.unsupportedActiveDisplayCount(activeDisplayIDs.count)
        }
        guard activeDisplayIDs.contains(targetDisplayID),
            CGDisplayIsOnline(targetDisplayID) != 0,
            CGDisplayIsActive(targetDisplayID) != 0,
            CGDisplayIsAsleep(targetDisplayID) == 0
        else {
            throw DisplayControlError.noEspressoDisplay
        }

        var displays: [LayoutDisplay] = []
        for displayID in activeDisplayIDs {
            guard CGDisplayIsInMirrorSet(displayID) == 0 else {
                throw DisplayControlError.mirroredDisplayUnsupported
            }
            let frame = DisplayFrame(bounds: CGDisplayBounds(displayID))
            guard frame.width > 0, frame.height > 0 else {
                throw DisplayControlError.invalidDisplayGeometry
            }
            let kind: LayoutDisplay.Kind
            if displayID == targetDisplayID {
                kind = .espresso
            } else if CGDisplayIsBuiltin(displayID) != 0 {
                kind = .builtIn
            } else {
                kind = .external
            }
            displays.append(
                LayoutDisplay(
                    id: displayID,
                    frame: frame,
                    kind: kind,
                    isMain: displayID == CGMainDisplayID()
                )
            )
        }

        let layout = DisplayLayout(displays: displays, espressoID: targetDisplayID)
        guard let anchor = layout.defaultAnchor, layout.espresso != nil else {
            throw DisplayControlError.noAnchorDisplay
        }
        guard CGDisplayIsOnline(anchor.id) != 0,
            CGDisplayIsActive(anchor.id) != 0,
            CGDisplayIsAsleep(anchor.id) == 0
        else {
            throw DisplayControlError.noAnchorDisplay
        }

        return DisplayGeometrySnapshot(layout: layout, placement: layout.currentPlacement())
    }

    /// Parks the Espresso clear of every other display for the rotation
    /// sequence; see `DisplayLayout.stagingPlacement()`.
    @discardableResult
    public func applyStaging(
        targetDisplayID: CGDirectDisplayID
    ) async throws -> DisplayGeometrySnapshot {
        let layout = try snapshot(targetDisplayID: targetDisplayID).layout
        guard let placement = layout.stagingPlacement() else {
            throw DisplayControlError.placementOverlapsDisplay
        }
        return try await apply(placement, targetDisplayID: targetDisplayID)
    }

    @discardableResult
    public func apply(
        _ placement: DisplayPlacement,
        targetDisplayID: CGDirectDisplayID
    ) async throws -> DisplayGeometrySnapshot {
        let original = try snapshot(targetDisplayID: targetDisplayID)
        let originalActiveDisplayIDs = try activeDisplayIDs()
        let originalMainDisplayID = CGMainDisplayID()
        let originalRotation = normalizedRotation(targetDisplayID)
        guard let requestedOrigin = original.layout.origin(for: placement) else {
            throw DisplayControlError.noAnchorDisplay
        }
        guard !original.layout.overlapsOtherDisplay(espressoAt: requestedOrigin) else {
            throw DisplayControlError.placementOverlapsDisplay
        }

        if originMatches(original.espressoFrame.origin, requestedOrigin) {
            return original
        }

        // With the Espresso as the main display its origin is fixed, so the
        // rest of the layout moves instead; otherwise only the Espresso does.
        let espressoIsMain = targetDisplayID == originalMainDisplayID
        let moves: [CGDirectDisplayID: DisplayOrigin]
        let rollback: [CGDirectDisplayID: DisplayOrigin]
        if espressoIsMain {
            moves = original.layout.originsOfOthers(movingEspressoTo: requestedOrigin)
            rollback = Dictionary(uniqueKeysWithValues: original.layout.anchors.map { ($0.id, $0.frame.origin) })
        } else {
            moves = [targetDisplayID: requestedOrigin]
            rollback = [targetDisplayID: original.espressoFrame.origin]
        }

        try configureOrigins(moves)
        if try await waitForOrigins(moves) {
            return try snapshot(targetDisplayID: targetDisplayID)
        }

        let actualOrigin = espressoOriginRelativeToOthers(
            original: original, targetDisplayID: targetDisplayID, espressoIsMain: espressoIsMain
        )
        guard
            try environmentMatches(
                activeDisplayIDs: originalActiveDisplayIDs,
                mainDisplayID: originalMainDisplayID,
                targetDisplayID: targetDisplayID,
                original: original,
                originalRotation: originalRotation,
                othersMovedByLatte: espressoIsMain
            )
        else {
            throw DisplayControlError.arrangementEnvironmentChanged
        }
        do {
            try configureOrigins(rollback)
            guard try await waitForOrigins(rollback) else {
                throw DisplayControlError.arrangementRollbackFailed(
                    expected: original.espressoFrame.origin,
                    actual: espressoOriginRelativeToOthers(
                        original: original, targetDisplayID: targetDisplayID, espressoIsMain: espressoIsMain)
                )
            }
        } catch {
            throw DisplayControlError.arrangementRollbackFailed(
                expected: original.espressoFrame.origin,
                actual: espressoOriginRelativeToOthers(
                    original: original, targetDisplayID: targetDisplayID, espressoIsMain: espressoIsMain)
            )
        }

        throw DisplayControlError.arrangementDidNotApply(
            expected: requestedOrigin,
            actual: actualOrigin
        )
    }

    /// The Espresso's origin as the placement maths sees it. When the
    /// Espresso is main its own origin never moves, so the anchor's movement
    /// says where the Espresso now sits relative to the rest.
    private func espressoOriginRelativeToOthers(
        original: DisplayGeometrySnapshot,
        targetDisplayID: CGDirectDisplayID,
        espressoIsMain: Bool
    ) -> DisplayOrigin {
        let now = DisplayFrame(bounds: CGDisplayBounds(targetDisplayID)).origin
        guard espressoIsMain, let anchor = original.layout.defaultAnchor else { return now }
        let anchorNow = DisplayFrame(bounds: CGDisplayBounds(anchor.id)).origin
        return DisplayOrigin(
            x: Int32(clamping: Int64(now.x) - (Int64(anchorNow.x) - Int64(anchor.frame.origin.x))),
            y: Int32(clamping: Int64(now.y) - (Int64(anchorNow.y) - Int64(anchor.frame.origin.y)))
        )
    }

    private func activeDisplayIDs() throws -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        var result = CGGetActiveDisplayList(0, nil, &count)
        guard result == .success else {
            throw DisplayControlError.operationFailed(
                "CGGetActiveDisplayList",
                result.rawValue
            )
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(count))
        result = CGGetActiveDisplayList(count, &displayIDs, &count)
        guard result == .success else {
            throw DisplayControlError.operationFailed(
                "CGGetActiveDisplayList",
                result.rawValue
            )
        }
        return Array(displayIDs.prefix(Int(count))).sorted()
    }

    private func environmentMatches(
        activeDisplayIDs expectedDisplayIDs: [CGDirectDisplayID],
        mainDisplayID: CGDirectDisplayID,
        targetDisplayID: CGDirectDisplayID,
        original: DisplayGeometrySnapshot,
        originalRotation: Int,
        othersMovedByLatte: Bool
    ) throws -> Bool {
        let targetFrame = DisplayFrame(bounds: CGDisplayBounds(targetDisplayID))
        // The other displays must be as they were, unless Latte itself moved
        // them; then only their sizes must still match.
        let othersUnchanged = original.layout.anchors.allSatisfy { anchor in
            let frame = DisplayFrame(bounds: CGDisplayBounds(anchor.id))
            let sameShape = frame.width == anchor.frame.width && frame.height == anchor.frame.height
            return CGDisplayIsInMirrorSet(anchor.id) == 0 && (othersMovedByLatte ? sameShape : frame == anchor.frame)
        }
        return try activeDisplayIDs() == expectedDisplayIDs
            && CGMainDisplayID() == mainDisplayID
            && CGDisplayIsInMirrorSet(targetDisplayID) == 0
            && othersUnchanged
            && targetFrame.width == original.espressoFrame.width
            && targetFrame.height == original.espressoFrame.height
            && normalizedRotation(targetDisplayID) == originalRotation
    }

    /// Moves every listed display in one configuration transaction.
    private func configureOrigins(_ origins: [CGDirectDisplayID: DisplayOrigin]) throws {
        var configuration: CGDisplayConfigRef?
        let beginResult = CGBeginDisplayConfiguration(&configuration)
        guard beginResult == .success else {
            throw DisplayControlError.operationFailed(
                "CGBeginDisplayConfiguration",
                beginResult.rawValue
            )
        }

        for (displayID, origin) in origins.sorted(by: { $0.key < $1.key }) {
            let configureResult = CGConfigureDisplayOrigin(
                configuration,
                displayID,
                origin.x,
                origin.y
            )
            guard configureResult == .success else {
                CGCancelDisplayConfiguration(configuration)
                throw DisplayControlError.operationFailed(
                    "CGConfigureDisplayOrigin",
                    configureResult.rawValue
                )
            }
        }

        let completeResult = CGCompleteDisplayConfiguration(configuration, persistence)
        guard completeResult == .success else {
            throw DisplayControlError.displayConfigurationFailed(completeResult.rawValue)
        }
    }

    private func originsMatch(_ expected: [CGDirectDisplayID: DisplayOrigin]) -> Bool {
        expected.allSatisfy { displayID, origin in
            originMatches(DisplayFrame(bounds: CGDisplayBounds(displayID)).origin, origin)
        }
    }

    private func waitForOrigins(_ expected: [CGDirectDisplayID: DisplayOrigin]) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: verificationTimeout)

        while clock.now < deadline {
            if originsMatch(expected) {
                return true
            }
            try await Task.sleep(for: pollInterval)
        }

        return originsMatch(expected)
    }

    private func originMatches(
        _ actual: DisplayOrigin,
        _ expected: DisplayOrigin,
        tolerance: Int32 = 2
    ) -> Bool {
        abs(Int64(actual.x) - Int64(expected.x)) <= Int64(tolerance)
            && abs(Int64(actual.y) - Int64(expected.y)) <= Int64(tolerance)
    }

    private func normalizedRotation(_ displayID: CGDirectDisplayID) -> Int {
        DisplayRotation.normalizedDegrees(Int(CGDisplayRotation(displayID).rounded()))
    }
}
