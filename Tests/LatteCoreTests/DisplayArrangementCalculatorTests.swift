import Testing

@testable import LatteCore

@Suite("Display arrangement calculator")
struct DisplayArrangementCalculatorTests {
    private let laptop = DisplayFrame(
        origin: DisplayOrigin(x: 0, y: 0),
        width: 1_728,
        height: 1_117
    )

    @Test("Landscape Espresso is centered flush on every side")
    func landscapeOrigins() {
        let espresso = DisplayFrame(
            origin: DisplayOrigin(x: -1_080, y: -1_080),
            width: 1_920,
            height: 1_080
        )

        #expect(origin(.above, target: espresso) == DisplayOrigin(x: -96, y: -1_080))
        #expect(origin(.below, target: espresso) == DisplayOrigin(x: -96, y: 1_117))
        #expect(origin(.left, target: espresso) == DisplayOrigin(x: -1_920, y: 19))
        #expect(origin(.right, target: espresso) == DisplayOrigin(x: 1_728, y: 19))
    }

    @Test("Portrait Espresso uses its post-rotation dimensions")
    func portraitOrigins() {
        let espresso = DisplayFrame(
            origin: DisplayOrigin(x: -96, y: -1_080),
            width: 1_080,
            height: 1_920
        )

        #expect(origin(.above, target: espresso) == DisplayOrigin(x: 324, y: -1_920))
        #expect(origin(.below, target: espresso) == DisplayOrigin(x: 324, y: 1_117))
        #expect(origin(.left, target: espresso) == DisplayOrigin(x: -1_080, y: -402))
        #expect(origin(.right, target: espresso) == DisplayOrigin(x: 1_728, y: -402))
    }

    @Test("Known positions are detected with small system rounding tolerance")
    func arrangementDetection() {
        let above = DisplayFrame(
            origin: DisplayOrigin(x: -95, y: -1_081),
            width: 1_920,
            height: 1_080
        )
        let custom = DisplayFrame(
            origin: DisplayOrigin(x: -700, y: -1_080),
            width: 1_920,
            height: 1_080
        )

        #expect(
            DisplayArrangementCalculator.arrangement(of: above, relativeTo: laptop)
                == .above
        )
        #expect(
            DisplayArrangementCalculator.arrangement(of: custom, relativeTo: laptop)
                == nil
        )
    }

    private func origin(
        _ arrangement: DisplayArrangement,
        target: DisplayFrame
    ) -> DisplayOrigin {
        DisplayArrangementCalculator.origin(
            for: .centered(arrangement),
            targetSize: target,
            relativeTo: laptop
        )
    }
}
