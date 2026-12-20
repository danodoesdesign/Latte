public enum DisplayArrangementCalculator {
    /// The target origin for a placement. Along the shared edge the target can
    /// slide between the two extremes that keep `DisplayPlacement.minimumOverlap`
    /// points in common with the anchor; offset 0.5 centres it exactly as the
    /// presets always have.
    public static func origin(
        for placement: DisplayPlacement,
        targetSize: DisplayFrame,
        relativeTo anchor: DisplayFrame
    ) -> DisplayOrigin {
        let anchorX = Int64(anchor.origin.x)
        let anchorY = Int64(anchor.origin.y)
        let anchorWidth = Int64(anchor.width)
        let anchorHeight = Int64(anchor.height)
        let targetWidth = Int64(targetSize.width)
        let targetHeight = Int64(targetSize.height)

        let x: Int64
        let y: Int64
        switch placement.side {
        case .above:
            x = anchorX + slide(anchorExtent: anchorWidth, targetExtent: targetWidth, offset: placement.offset)
            y = anchorY - targetHeight
        case .below:
            x = anchorX + slide(anchorExtent: anchorWidth, targetExtent: targetWidth, offset: placement.offset)
            y = anchorY + anchorHeight
        case .left:
            x = anchorX - targetWidth
            y = anchorY + slide(anchorExtent: anchorHeight, targetExtent: targetHeight, offset: placement.offset)
        case .right:
            x = anchorX + anchorWidth
            y = anchorY + slide(anchorExtent: anchorHeight, targetExtent: targetHeight, offset: placement.offset)
        }

        return DisplayOrigin(x: Int32(clamping: x), y: Int32(clamping: y))
    }

    public static func arrangement(
        of target: DisplayFrame,
        relativeTo anchor: DisplayFrame,
        tolerance: Int32 = 2
    ) -> DisplayArrangement? {
        DisplayArrangement.allCases.first { arrangement in
            let expected = origin(
                for: .centered(arrangement),
                targetSize: target,
                relativeTo: anchor
            )
            return abs(Int64(target.origin.x) - Int64(expected.x)) <= Int64(tolerance)
                && abs(Int64(target.origin.y) - Int64(expected.y)) <= Int64(tolerance)
        }
    }

    /// The placement a frame currently occupies, or `nil` when it is not flush
    /// against one side of the anchor with the minimum overlap.
    public static func placement(
        of target: DisplayFrame,
        relativeTo anchor: DisplayFrame,
        tolerance: Int32 = 2
    ) -> DisplayPlacement? {
        if let preset = arrangement(of: target, relativeTo: anchor, tolerance: tolerance) {
            return .centered(preset)
        }

        let anchorX = Int64(anchor.origin.x), anchorY = Int64(anchor.origin.y)
        let anchorRight = anchorX + Int64(anchor.width)
        let anchorBottom = anchorY + Int64(anchor.height)
        let targetX = Int64(target.origin.x), targetY = Int64(target.origin.y)
        let targetRight = targetX + Int64(target.width)
        let targetBottom = targetY + Int64(target.height)
        let tol = Int64(tolerance)

        let side: DisplayArrangement
        let along: Int64
        let anchorExtent: Int64
        let targetExtent: Int64
        if abs(targetBottom - anchorY) <= tol {
            side = .above; along = targetX - anchorX
            anchorExtent = Int64(anchor.width); targetExtent = Int64(target.width)
        } else if abs(targetY - anchorBottom) <= tol {
            side = .below; along = targetX - anchorX
            anchorExtent = Int64(anchor.width); targetExtent = Int64(target.width)
        } else if abs(targetRight - anchorX) <= tol {
            side = .left; along = targetY - anchorY
            anchorExtent = Int64(anchor.height); targetExtent = Int64(target.height)
        } else if abs(targetX - anchorRight) <= tol {
            side = .right; along = targetY - anchorY
            anchorExtent = Int64(anchor.height); targetExtent = Int64(target.height)
        } else {
            return nil
        }

        let range = slideRange(anchorExtent: anchorExtent, targetExtent: targetExtent)
        guard range.length > 0, along >= range.start - tol, along <= range.start + range.length + tol else {
            return nil
        }
        return DisplayPlacement(side: side, offset: Double(along - range.start) / Double(range.length))
    }

    /// The placement nearest to a proposed target origin, for dragging: the
    /// target is snapped flush to whichever side of the anchor is closest and
    /// slid along it as far as the pointer asks, within the overlap limits.
    public static func snappedPlacement(
        forProposedOrigin proposed: DisplayOrigin,
        targetSize: DisplayFrame,
        relativeTo anchor: DisplayFrame,
        restrictedTo only: DisplayArrangement? = nil
    ) -> DisplayPlacement {
        let anchorX = Int64(anchor.origin.x), anchorY = Int64(anchor.origin.y)
        let sides = only.map { [$0] } ?? DisplayArrangement.allCases
        let candidates = sides.map { side -> DisplayPlacement in
            let along: Int64
            let anchorExtent: Int64
            let targetExtent: Int64
            switch side {
            case .above, .below:
                along = Int64(proposed.x) - anchorX
                anchorExtent = Int64(anchor.width); targetExtent = Int64(targetSize.width)
            case .left, .right:
                along = Int64(proposed.y) - anchorY
                anchorExtent = Int64(anchor.height); targetExtent = Int64(targetSize.height)
            }
            let range = slideRange(anchorExtent: anchorExtent, targetExtent: targetExtent)
            let offset = range.length > 0 ? Double(along - range.start) / Double(range.length) : 0.5
            return DisplayPlacement(side: side, offset: offset)
        }

        return candidates.min { lhs, rhs in
            distanceSquared(origin(for: lhs, targetSize: targetSize, relativeTo: anchor), proposed)
                < distanceSquared(origin(for: rhs, targetSize: targetSize, relativeTo: anchor), proposed)
        } ?? .centered(.above)
    }

    private static func slideRange(anchorExtent: Int64, targetExtent: Int64) -> (start: Int64, length: Int64) {
        let overlap = min(Int64(DisplayPlacement.minimumOverlap), anchorExtent, targetExtent)
        let start = -targetExtent + overlap
        let end = anchorExtent - overlap
        return (start, max(0, end - start))
    }

    private static func slide(anchorExtent: Int64, targetExtent: Int64, offset: Double) -> Int64 {
        let range = slideRange(anchorExtent: anchorExtent, targetExtent: targetExtent)
        // Round the final coordinate so 0.5 reproduces the presets' rounding exactly.
        return Int64((Double(range.start) + Double(range.length) * offset).rounded())
    }

    private static func distanceSquared(_ a: DisplayOrigin, _ b: DisplayOrigin) -> Int64 {
        let dx = Int64(a.x) - Int64(b.x)
        let dy = Int64(a.y) - Int64(b.y)
        return dx * dx + dy * dy
    }
}
