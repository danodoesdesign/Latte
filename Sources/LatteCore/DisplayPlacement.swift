/// Where the Espresso sits against the built-in display: the side it touches
/// and how far along that edge it slides. `offset` runs from 0 (as far toward
/// the start of the edge as the minimum overlap allows) to 1; 0.5 is centred,
/// which is what the four `DisplayArrangement` presets mean.
public struct DisplayPlacement: Hashable, Sendable {
    public var side: DisplayArrangement
    public var offset: Double
    /// The display the placement is relative to; `nil` means the layout's
    /// default anchor (the built-in display, or the main display without one).
    public var anchorDisplayID: UInt32?

    /// Points of shared edge the two displays must keep so the pointer can
    /// always cross between them, mirroring System Settings' snapping.
    public static let minimumOverlap: Int32 = 40

    public init(side: DisplayArrangement, offset: Double = 0.5, anchorDisplayID: UInt32? = nil) {
        self.side = side
        self.offset = min(max(offset.isFinite ? offset : 0.5, 0), 1)
        self.anchorDisplayID = anchorDisplayID
    }

    public static func centered(_ side: DisplayArrangement) -> DisplayPlacement {
        DisplayPlacement(side: side)
    }

    public var isCentered: Bool {
        abs(offset - 0.5) < 0.0005
    }

    /// The preset this placement equals, or `nil` for a custom position.
    /// Presets are always relative to the default anchor.
    public var arrangement: DisplayArrangement? {
        isCentered && anchorDisplayID == nil ? side : nil
    }

    /// Stable text form for UserDefaults and the rotation helper's arguments:
    /// `above` for a preset, `above@0.2500` for a custom position, with
    /// `#<display-id>` appended when anchored to a display other than the default.
    public var encoded: String {
        var text = isCentered ? side.rawValue : "\(side.rawValue)@\(String(format: "%.4f", offset))"
        if let anchorDisplayID {
            text += "#\(anchorDisplayID)"
        }
        return text
    }

    public init?(encoded: String) {
        let anchorParts = encoded.split(separator: "#", maxSplits: 1).map(String.init)
        var anchorDisplayID: UInt32?
        if anchorParts.count == 2 {
            guard let id = UInt32(anchorParts[1]) else { return nil }
            anchorDisplayID = id
        }
        let parts = anchorParts[0].split(separator: "@", maxSplits: 1).map(String.init)
        guard let first = parts.first, let side = DisplayArrangement(rawValue: first) else {
            return nil
        }
        if parts.count == 2 {
            guard let offset = Double(parts[1]), offset.isFinite else { return nil }
            self.init(side: side, offset: offset, anchorDisplayID: anchorDisplayID)
        } else {
            self.init(side: side, anchorDisplayID: anchorDisplayID)
        }
    }

    public var title: String {
        isCentered ? side.title : "Custom (\(side.title.lowercased()))"
    }
}
