/// Everything the app asks of the display controller, so the app's model can
/// be driven by a fake in tests. `EspressoDisplayController` is the real one.
public protocol DisplayControlling: Sendable {
    func refresh() async throws -> DisplaySnapshot
    func readSensorRotation() async throws -> DisplayRotation?
    func readMacOSRotation() async throws -> DisplayRotation
    func arrangementSnapshot() async throws -> DisplayGeometrySnapshot
    @discardableResult
    func arrange(_ placement: DisplayPlacement) async throws -> DisplayGeometrySnapshot
    func writeBrightness(_ value: Int) async throws
    func setBrightness(_ value: Int) async throws -> DisplaySnapshot
    func setRotation(_ rotation: DisplayRotation) async throws -> DisplaySnapshot
    func setRotation(
        _ rotation: DisplayRotation,
        placement: DisplayPlacement,
        fallbackPlacement: DisplayPlacement?
    ) async throws -> DisplaySnapshot
}

extension EspressoDisplayController: DisplayControlling {}
