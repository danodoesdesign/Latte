/// Every active display in CoreGraphics global coordinates, with the Espresso
/// singled out. All placement maths for setups with more than one other
/// display goes through here; a plain laptop-plus-Espresso pair reduces to the
/// single-anchor calculator exactly.
public struct DisplayLayout: Hashable, Sendable {
    public let displays: [LayoutDisplay]
    public let espressoID: UInt32

    public init(displays: [LayoutDisplay], espressoID: UInt32) {
        self.displays = displays
        self.espressoID = espressoID
    }

    public var espresso: LayoutDisplay? {
        displays.first { $0.id == espressoID }
    }

    /// Displays the Espresso can be placed against.
    public var anchors: [LayoutDisplay] {
        displays.filter { $0.id != espressoID }
    }

    /// The display presets are relative to: the built-in display when there is
    /// one, otherwise the main display (a Mac mini or Mac Studio), otherwise
    /// the first other display.
    public var defaultAnchor: LayoutDisplay? {
        anchors.first { $0.kind == .builtIn }
            ?? anchors.first { $0.isMain }
            ?? anchors.first
    }

    /// The display a placement is relative to. A placement saved against a
    /// display that is no longer attached falls back to the default anchor.
    public func anchor(for placement: DisplayPlacement) -> LayoutDisplay? {
        if let id = placement.anchorDisplayID, let anchor = anchors.first(where: { $0.id == id }) {
            return anchor
        }
        return defaultAnchor
    }

    /// The Espresso origin a placement asks for, or `nil` when there is no
    /// other display at all.
    public func origin(for placement: DisplayPlacement) -> DisplayOrigin? {
        guard let anchor = anchor(for: placement), let espresso else { return nil }
        return DisplayArrangementCalculator.origin(
            for: placement,
            targetSize: espresso.frame,
            relativeTo: anchor.frame
        )
    }

    /// Whether the Espresso at `origin` would overlap any other display.
    /// Touching edges are fine.
    public func overlapsOtherDisplay(espressoAt origin: DisplayOrigin) -> Bool {
        guard let espresso else { return false }
        let candidate = DisplayFrame(origin: origin, width: espresso.frame.width, height: espresso.frame.height)
        return anchors.contains { $0.frame.intersects(candidate) }
    }

    /// The placement the Espresso currently occupies, anchored to whichever
    /// display it sits flush against; `nil` when it touches none of them.
    public func currentPlacement() -> DisplayPlacement? {
        guard let espresso else { return nil }
        let ordered = anchors.sorted { lhs, rhs in
            (lhs.id == defaultAnchor?.id) && rhs.id != defaultAnchor?.id
        }
        for anchor in ordered {
            if var placement = DisplayArrangementCalculator.placement(of: espresso.frame, relativeTo: anchor.frame) {
                placement.anchorDisplayID = anchor.id == defaultAnchor?.id ? nil : anchor.id
                return placement
            }
        }
        return nil
    }

    /// Where a drag to `proposed` would land: flush against the nearest side
    /// of the nearest display that leaves the Espresso clear of every other
    /// display. `nil` when no side has room.
    public func snappedPlacement(forProposedOrigin proposed: DisplayOrigin) -> DisplayPlacement? {
        guard let espresso else { return nil }
        var best: (placement: DisplayPlacement, distance: Int64)?
        for anchor in anchors {
            for side in DisplayArrangement.allCases {
                var candidate = DisplayArrangementCalculator.snappedPlacement(
                    forProposedOrigin: proposed,
                    targetSize: espresso.frame,
                    relativeTo: anchor.frame,
                    restrictedTo: side
                )
                candidate.anchorDisplayID = anchor.id == defaultAnchor?.id ? nil : anchor.id
                let origin = DisplayArrangementCalculator.origin(
                    for: candidate, targetSize: espresso.frame, relativeTo: anchor.frame)
                guard !overlapsOtherDisplay(espressoAt: origin) else { continue }
                let dx = Int64(origin.x) - Int64(proposed.x)
                let dy = Int64(origin.y) - Int64(proposed.y)
                let distance = dx * dx + dy * dy
                if best == nil || distance < best!.distance {
                    best = (candidate, distance)
                }
            }
        }
        return best?.placement
    }

    /// A clear spot to park the Espresso during the rotation sequence: as far
    /// right of everything as possible, vertically level with the default
    /// anchor. For a laptop-plus-Espresso pair this is exactly the centred
    /// Right preset the sequence has always used.
    public func stagingPlacement() -> DisplayPlacement? {
        guard let espresso, let anchor = defaultAnchor else { return nil }
        let maxX = anchors.map { Int64($0.frame.origin.x) + Int64($0.frame.width) }.max() ?? 0
        let centredY =
            Int64(anchor.frame.origin.y)
            + Int64((Double(Int64(anchor.frame.height) - Int64(espresso.frame.height)) / 2).rounded())
        let proposed = DisplayOrigin(x: Int32(clamping: maxX + 4_000), y: Int32(clamping: centredY))
        return snappedPlacement(forProposedOrigin: proposed)
    }

    /// Where the other displays must go for the Espresso to sit at
    /// `requested` relative to them while it stays where it is. macOS pins
    /// the main display at the origin, so with the Espresso as main the rest
    /// of the layout moves by the opposite amount, keeping its own shape.
    public func originsOfOthers(movingEspressoTo requested: DisplayOrigin) -> [UInt32: DisplayOrigin] {
        guard let espresso else { return [:] }
        let dx = Int64(requested.x) - Int64(espresso.frame.origin.x)
        let dy = Int64(requested.y) - Int64(espresso.frame.origin.y)
        var origins: [UInt32: DisplayOrigin] = [:]
        for anchor in anchors {
            origins[anchor.id] = DisplayOrigin(
                x: Int32(clamping: Int64(anchor.frame.origin.x) - dx),
                y: Int32(clamping: Int64(anchor.frame.origin.y) - dy)
            )
        }
        return origins
    }

    /// The layout after the displays named in `origins` move there.
    public func moving(to origins: [UInt32: DisplayOrigin]) -> DisplayLayout {
        DisplayLayout(
            displays: displays.map { display in
                guard let origin = origins[display.id] else { return display }
                return LayoutDisplay(
                    id: display.id,
                    frame: DisplayFrame(origin: origin, width: display.frame.width, height: display.frame.height),
                    kind: display.kind,
                    isMain: display.isMain
                )
            },
            espressoID: espressoID
        )
    }

    /// The bounds of every display, for drawing.
    public var bounds: DisplayFrame? {
        guard let first = displays.first else { return nil }
        var minX = Int64(first.frame.origin.x), minY = Int64(first.frame.origin.y)
        var maxX = minX + Int64(first.frame.width), maxY = minY + Int64(first.frame.height)
        for display in displays.dropFirst() {
            minX = min(minX, Int64(display.frame.origin.x))
            minY = min(minY, Int64(display.frame.origin.y))
            maxX = max(maxX, Int64(display.frame.origin.x) + Int64(display.frame.width))
            maxY = max(maxY, Int64(display.frame.origin.y) + Int64(display.frame.height))
        }
        return DisplayFrame(
            origin: DisplayOrigin(x: Int32(clamping: minX), y: Int32(clamping: minY)),
            width: Int32(clamping: maxX - minX),
            height: Int32(clamping: maxY - minY)
        )
    }
}

public struct LayoutDisplay: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case builtIn
        case external
        case espresso
    }

    public let id: UInt32
    public let frame: DisplayFrame
    public let kind: Kind
    public let isMain: Bool

    public init(id: UInt32, frame: DisplayFrame, kind: Kind, isMain: Bool) {
        self.id = id
        self.frame = frame
        self.kind = kind
        self.isMain = isMain
    }
}

extension DisplayFrame {
    /// Strict overlap: sharing an edge does not count.
    public func intersects(_ other: DisplayFrame) -> Bool {
        let aMinX = Int64(origin.x), aMaxX = aMinX + Int64(width)
        let aMinY = Int64(origin.y), aMaxY = aMinY + Int64(height)
        let bMinX = Int64(other.origin.x), bMaxX = bMinX + Int64(other.width)
        let bMinY = Int64(other.origin.y), bMaxY = bMinY + Int64(other.height)
        return aMinX < bMaxX && bMinX < aMaxX && aMinY < bMaxY && bMinY < aMaxY
    }
}
