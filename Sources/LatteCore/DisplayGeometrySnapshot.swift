/// The arrangement state read from CoreGraphics: every active display and
/// where the Espresso sits against the others.
public struct DisplayGeometrySnapshot: Equatable, Sendable {
    public let layout: DisplayLayout
    /// The side and slide the Espresso occupies, including off-centre
    /// positions; `nil` when it is not flush against another display.
    public let placement: DisplayPlacement?

    public init(layout: DisplayLayout, placement: DisplayPlacement?) {
        self.layout = layout
        self.placement = placement
    }

    /// The Espresso's frame in global points. The service only builds a
    /// snapshot after confirming the Espresso is in the layout.
    public var espressoFrame: DisplayFrame {
        layout.espresso?.frame ?? DisplayFrame(origin: DisplayOrigin(x: 0, y: 0), width: 0, height: 0)
    }

    /// The preset the Espresso is on, or `nil` for a custom position.
    public var arrangement: DisplayArrangement? {
        placement?.arrangement
    }
}
