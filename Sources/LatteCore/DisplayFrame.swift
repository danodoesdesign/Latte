import CoreGraphics

public struct DisplayFrame: Hashable, Sendable {
    public let origin: DisplayOrigin
    public let width: Int32
    public let height: Int32

    public init(origin: DisplayOrigin, width: Int32, height: Int32) {
        self.origin = origin
        self.width = width
        self.height = height
    }

    init(bounds: CGRect) {
        origin = DisplayOrigin(
            x: Int32(clamping: Int(bounds.origin.x.rounded())),
            y: Int32(clamping: Int(bounds.origin.y.rounded()))
        )
        width = Int32(clamping: Int(bounds.width.rounded()))
        height = Int32(clamping: Int(bounds.height.rounded()))
    }
}
