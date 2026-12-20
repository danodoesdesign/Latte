import Testing

@testable import LatteCore

@Suite("Display placement")
struct DisplayPlacementTests {
    private let laptop = DisplayFrame(origin: DisplayOrigin(x: 0, y: 0), width: 1_728, height: 1_117)
    private let landscape = DisplayFrame(origin: DisplayOrigin(x: 0, y: 0), width: 1_920, height: 1_080)

    @Test("Centred placements reproduce the four preset origins exactly")
    func centeredMatchesPreset() {
        let expected: [DisplayArrangement: DisplayOrigin] = [
            .above: DisplayOrigin(x: -96, y: -1_080),
            .below: DisplayOrigin(x: -96, y: 1_117),
            .left: DisplayOrigin(x: -1_920, y: 19),
            .right: DisplayOrigin(x: 1_728, y: 19),
        ]
        for (side, origin) in expected {
            #expect(
                DisplayArrangementCalculator.origin(for: .centered(side), targetSize: landscape, relativeTo: laptop)
                    == origin)
        }
    }

    @Test("Offsets 0 and 1 keep the minimum overlap with the anchor")
    func extremesKeepOverlap() {
        let start = DisplayArrangementCalculator.origin(
            for: DisplayPlacement(side: .above, offset: 0), targetSize: landscape, relativeTo: laptop
        )
        let end = DisplayArrangementCalculator.origin(
            for: DisplayPlacement(side: .above, offset: 1), targetSize: landscape, relativeTo: laptop
        )
        #expect(start == DisplayOrigin(x: -1_920 + 40, y: -1_080))
        #expect(end == DisplayOrigin(x: 1_728 - 40, y: -1_080))

        let leftStart = DisplayArrangementCalculator.origin(
            for: DisplayPlacement(side: .left, offset: 0), targetSize: landscape, relativeTo: laptop
        )
        #expect(leftStart == DisplayOrigin(x: -1_920, y: -1_080 + 40))
    }

    @Test("Placements round-trip through detection")
    func detectionRoundTrip() {
        let placement = DisplayPlacement(side: .right, offset: 0.25)
        let origin = DisplayArrangementCalculator.origin(for: placement, targetSize: landscape, relativeTo: laptop)
        let frame = DisplayFrame(origin: origin, width: landscape.width, height: landscape.height)
        let detected = DisplayArrangementCalculator.placement(of: frame, relativeTo: laptop)
        #expect(detected?.side == .right)
        #expect(abs((detected?.offset ?? 0) - 0.25) < 0.001)
        #expect(detected?.arrangement == nil)
    }

    @Test("A preset frame detects as a centred placement, a gap detects as nothing")
    func presetAndGap() {
        let above = DisplayFrame(origin: DisplayOrigin(x: -95, y: -1_081), width: 1_920, height: 1_080)
        #expect(DisplayArrangementCalculator.placement(of: above, relativeTo: laptop) == .centered(.above))

        let gapped = DisplayFrame(origin: DisplayOrigin(x: -96, y: -1_200), width: 1_920, height: 1_080)
        #expect(DisplayArrangementCalculator.placement(of: gapped, relativeTo: laptop) == nil)
    }

    @Test("Dragging snaps to the nearest side and slides along it")
    func snapping() {
        let nearTopLeft = DisplayArrangementCalculator.snappedPlacement(
            forProposedOrigin: DisplayOrigin(x: -1_500, y: -1_100), targetSize: landscape, relativeTo: laptop
        )
        #expect(nearTopLeft.side == .above)
        #expect(nearTopLeft.offset < 0.2)

        let farRight = DisplayArrangementCalculator.snappedPlacement(
            forProposedOrigin: DisplayOrigin(x: 2_500, y: 400), targetSize: landscape, relativeTo: laptop
        )
        #expect(farRight.side == .right)
        #expect(farRight.offset > 0.5)

        let centredBelow = DisplayArrangementCalculator.snappedPlacement(
            forProposedOrigin: DisplayOrigin(x: -96, y: 1_500), targetSize: landscape, relativeTo: laptop
        )
        #expect(centredBelow == .centered(.below))
    }

    @Test("Encoding round-trips and stays compatible with plain side names")
    func encoding() {
        #expect(DisplayPlacement(encoded: "above") == .centered(.above))
        #expect(DisplayPlacement.centered(.left).encoded == "left")
        let custom = DisplayPlacement(side: .below, offset: 0.125)
        #expect(DisplayPlacement(encoded: custom.encoded) == custom)
        #expect(DisplayPlacement(encoded: "sideways") == nil)
        #expect(DisplayPlacement(encoded: "above@nan") == nil)
    }
}
