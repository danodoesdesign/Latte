import Testing

@testable import LatteCore

/// Layout scenarios beyond a single laptop: a work desk with two monitors
/// above the laptop, and desktop Macs with no built-in display at all.
@Suite("Display layouts")
struct DisplayLayoutTests {
    private static let espressoID: UInt32 = 900
    private static let laptopID: UInt32 = 1
    private static let monitorAID: UInt32 = 2
    private static let monitorBID: UInt32 = 3

    private static func frame(_ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32) -> DisplayFrame {
        DisplayFrame(origin: DisplayOrigin(x: x, y: y), width: w, height: h)
    }

    private static func espresso(_ x: Int32, _ y: Int32, portrait: Bool = false) -> LayoutDisplay {
        LayoutDisplay(
            id: espressoID,
            frame: portrait ? frame(x, y, 1_080, 1_920) : frame(x, y, 1_920, 1_080),
            kind: .espresso,
            isMain: false
        )
    }

    /// MacBook Pro alone, Espresso centred above: the setup everything was verified on.
    static let laptopPair = DisplayLayout(
        displays: [
            LayoutDisplay(id: laptopID, frame: frame(0, 0, 1_728, 1_117), kind: .builtIn, isMain: true),
            espresso(-96, -1_080),
        ],
        espressoID: espressoID
    )

    /// The Espresso as the main display, centred above the laptop.
    static let espressoMain = DisplayLayout(
        displays: [
            LayoutDisplay(id: espressoID, frame: frame(0, 0, 1_920, 1_080), kind: .espresso, isMain: true),
            LayoutDisplay(id: laptopID, frame: frame(96, 1_080, 1_728, 1_117), kind: .builtIn, isMain: false),
        ],
        espressoID: espressoID
    )

    /// The Espresso as the main display with a laptop and a monitor below it.
    static let espressoMainDesk = DisplayLayout(
        displays: [
            LayoutDisplay(id: espressoID, frame: frame(0, 0, 1_920, 1_080), kind: .espresso, isMain: true),
            LayoutDisplay(id: laptopID, frame: frame(96, 1_080, 1_728, 1_117), kind: .builtIn, isMain: false),
            LayoutDisplay(id: monitorAID, frame: frame(1_824, 1_080, 2_560, 1_440), kind: .external, isMain: false),
        ],
        espressoID: espressoID
    )

    /// Work desk: two 27" monitors side by side above the laptop, laptop is main.
    static let workDesk = DisplayLayout(
        displays: [
            LayoutDisplay(id: laptopID, frame: frame(0, 0, 1_728, 1_117), kind: .builtIn, isMain: true),
            LayoutDisplay(id: monitorAID, frame: frame(-1_696, -1_440, 2_560, 1_440), kind: .external, isMain: false),
            LayoutDisplay(id: monitorBID, frame: frame(864, -1_440, 2_560, 1_440), kind: .external, isMain: false),
            espresso(3_424, -1_260),
        ],
        espressoID: espressoID
    )

    /// Mac mini: one external monitor is main, no built-in display.
    static let macMini = DisplayLayout(
        displays: [
            LayoutDisplay(id: monitorAID, frame: frame(0, 0, 2_560, 1_440), kind: .external, isMain: true),
            espresso(2_560, 180),
        ],
        espressoID: espressoID
    )

    /// Mac Studio with two monitors side by side, Espresso parked at the far right.
    static let macStudio = DisplayLayout(
        displays: [
            LayoutDisplay(id: monitorAID, frame: frame(0, 0, 2_560, 1_440), kind: .external, isMain: true),
            LayoutDisplay(id: monitorBID, frame: frame(2_560, 0, 2_560, 1_440), kind: .external, isMain: false),
            espresso(5_120, 180),
        ],
        espressoID: espressoID
    )

    @Test("A laptop pair reduces to the single-anchor presets and stages at centred Right")
    func laptopPairMatchesLegacy() throws {
        let layout = Self.laptopPair
        #expect(layout.defaultAnchor?.id == Self.laptopID)
        #expect(layout.currentPlacement() == .centered(.above))
        for side in DisplayArrangement.allCases {
            let expected = DisplayArrangementCalculator.origin(
                for: .centered(side), targetSize: try #require(layout.espresso).frame,
                relativeTo: try #require(layout.defaultAnchor).frame
            )
            #expect(layout.origin(for: .centered(side)) == expected)
        }
        let staging = try #require(layout.stagingPlacement())
        #expect(staging.anchorDisplayID == nil)
        #expect(layout.origin(for: staging) == layout.origin(for: .centered(.right)))
    }

    @Test("On the work desk the Espresso anchors to the monitor it touches")
    func workDeskDetection() throws {
        let placement = try #require(Self.workDesk.currentPlacement())
        #expect(placement.side == .right)
        #expect(placement.anchorDisplayID == Self.monitorBID)
        #expect(placement.arrangement == nil)
    }

    @Test("Above the laptop is taken by the monitors, so a drag there lands elsewhere without overlap")
    func workDeskRejectsOverlap() throws {
        let layout = Self.workDesk
        #expect(layout.overlapsOtherDisplay(espressoAt: DisplayOrigin(x: -96, y: -1_080)))
        let snapped = try #require(layout.snappedPlacement(forProposedOrigin: DisplayOrigin(x: -96, y: -1_080)))
        let origin = try #require(layout.origin(for: snapped))
        #expect(!layout.overlapsOtherDisplay(espressoAt: origin))
        #expect(snapped.side != .above || snapped.anchorDisplayID != nil)
    }

    @Test("Dragging far right on the work desk snaps to the right monitor's edge")
    func workDeskSnapRight() throws {
        let snapped = try #require(
            Self.workDesk.snappedPlacement(forProposedOrigin: DisplayOrigin(x: 4_000, y: -1_300)))
        #expect(snapped.side == .right)
        #expect(snapped.anchorDisplayID == Self.monitorBID)
        let origin = try #require(Self.workDesk.origin(for: snapped))
        #expect(origin.x == 864 + 2_560)
    }

    @Test("Below the laptop stays available on the work desk")
    func workDeskBelowLaptop() throws {
        let snapped = try #require(Self.workDesk.snappedPlacement(forProposedOrigin: DisplayOrigin(x: -96, y: 1_200)))
        #expect(snapped == .centered(.below))
    }

    @Test("Staging on the work desk parks clear of every display")
    func workDeskStaging() throws {
        let staging = try #require(Self.workDesk.stagingPlacement())
        let origin = try #require(Self.workDesk.origin(for: staging))
        #expect(!Self.workDesk.overlapsOtherDisplay(espressoAt: origin))
        #expect(origin.x >= 864 + 2_560)
    }

    @Test("A Mac mini uses its main monitor as the anchor for the presets")
    func macMiniAnchor() throws {
        let layout = Self.macMini
        #expect(layout.defaultAnchor?.id == Self.monitorAID)
        #expect(layout.currentPlacement() == .centered(.right))
        #expect(layout.origin(for: .centered(.above)) == DisplayOrigin(x: 320, y: -1_080))
        #expect(layout.origin(for: .centered(.left)) == DisplayOrigin(x: -1_920, y: 180))
    }

    @Test("A Mac Studio with two monitors refuses Right of main because the second monitor is there")
    func macStudioRightOfMainOverlaps() throws {
        let layout = Self.macStudio
        let rightOfMain = try #require(layout.origin(for: .centered(.right)))
        #expect(layout.overlapsOtherDisplay(espressoAt: rightOfMain))
        let placement = try #require(layout.currentPlacement())
        #expect(placement.side == .right)
        #expect(placement.anchorDisplayID == Self.monitorBID)
        let staging = try #require(layout.stagingPlacement())
        #expect(layout.origin(for: staging)?.x == 5_120)
    }

    @Test("Portrait Espresso snaps with its rotated dimensions")
    func portraitOnMacMini() throws {
        var displays = Self.macMini.displays.filter { $0.id != Self.espressoID }
        displays.append(Self.espresso(2_560, -240, portrait: true))
        let layout = DisplayLayout(displays: displays, espressoID: Self.espressoID)
        #expect(layout.currentPlacement() == .centered(.right))
        let above = try #require(layout.origin(for: .centered(.above)))
        #expect(above == DisplayOrigin(x: 740, y: -1_920))
    }

    @Test("Placements encode their anchor and decode back")
    func anchorEncoding() {
        let placement = DisplayPlacement(side: .left, offset: 0.75, anchorDisplayID: 42)
        #expect(placement.encoded == "left@0.7500#42")
        #expect(DisplayPlacement(encoded: placement.encoded) == placement)
        #expect(DisplayPlacement(encoded: "above#7") == DisplayPlacement(side: .above, anchorDisplayID: 7))
        #expect(DisplayPlacement(encoded: "above#x") == nil)
        #expect(DisplayPlacement(side: .above, anchorDisplayID: 7).arrangement == nil)
    }

    @Test("With the Espresso as main, the others move by the opposite amount and it lands on the preset")
    func espressoMainMovesTheOthers() throws {
        let layout = Self.espressoMain
        #expect(layout.currentPlacement() == .centered(.above))

        let requested = try #require(layout.origin(for: .centered(.right)))
        let moved = layout.moving(to: layout.originsOfOthers(movingEspressoTo: requested))
        #expect(moved.espresso?.frame.origin == DisplayOrigin(x: 0, y: 0), "the main display never moves")
        #expect(moved.currentPlacement() == .centered(.right))
        #expect(moved.origin(for: .centered(.right)) == DisplayOrigin(x: 0, y: 0), "asking again is a no-op")
        #expect(!moved.overlapsOtherDisplay(espressoAt: DisplayOrigin(x: 0, y: 0)))
    }

    @Test("Moving the others keeps the rest of the layout's shape")
    func espressoMainKeepsTheBlock() throws {
        let layout = Self.espressoMainDesk
        let requested = try #require(layout.origin(for: .centered(.left)))
        let moved = layout.moving(to: layout.originsOfOthers(movingEspressoTo: requested))
        let before = layout.anchors.map(\.frame.origin)
        let after = moved.anchors.map(\.frame.origin)
        let dx = Int64(after[0].x) - Int64(before[0].x)
        let dy = Int64(after[0].y) - Int64(before[0].y)
        for (was, now) in zip(before, after) {
            #expect(Int64(now.x) - Int64(was.x) == dx && Int64(now.y) - Int64(was.y) == dy)
        }
        #expect(moved.currentPlacement() == .centered(.left))
    }
}
