import CoreGraphics

/// The display whose backlight macOS drives with the brightness keys: the
/// built-in panel while it is online (lid open), otherwise the main display,
/// which only has a backlight to drive when it is an Apple display.
public enum MacBacklitDisplay {
    /// Every display currently online, in macOS's order.
    public static func onlineDisplayIDs() -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    /// The built-in panel's id while it is online.
    public static func builtInDisplayID() -> CGDirectDisplayID? {
        onlineDisplayIDs().first { CGDisplayIsBuiltin($0) != 0 }
    }

    /// Whether the built-in panel is online. When it is, a failed backlight
    /// read is a fault; when it is not, there may simply be nothing to read.
    public static func builtInIsOnline() -> Bool {
        builtInDisplayID() != nil
    }

    /// The display to read and write the Mac's brightness on.
    public static func displayID() -> CGDirectDisplayID {
        builtInDisplayID() ?? CGMainDisplayID()
    }
}
