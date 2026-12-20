import AppKit

/// A global key combination: modifier flags plus either a hardware key code
/// or one of the keyboard's brightness media keys.
struct KeyboardShortcutSpec: Hashable, Sendable {
    enum Key: Hashable, Sendable {
        case keyCode(UInt16)
        case brightnessUp
        case brightnessDown
    }

    var key: Key
    /// Raw `NSEvent.ModifierFlags`, restricted to ⌃⌥⇧⌘. The fn bit is ignored
    /// because macOS sets it for every function and arrow key on its own.
    var modifiersRawValue: UInt

    static let relevantModifiers: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    private static let functionKeyCodes: Set<UInt16> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
    ]

    init(key: Key, modifiers: NSEvent.ModifierFlags) {
        self.key = key
        self.modifiersRawValue = modifiers.intersection(Self.relevantModifiers).rawValue
    }

    var modifiers: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifiersRawValue)
    }

    static let defaultBrightnessUp = KeyboardShortcutSpec(key: .brightnessUp, modifiers: [.command, .option])
    static let defaultBrightnessDown = KeyboardShortcutSpec(key: .brightnessDown, modifiers: [.command, .option])

    // MARK: Persistence

    var encoded: String {
        let keyPart: String
        switch key {
        case .keyCode(let code):
            keyPart = "k\(code)"
        case .brightnessUp:
            keyPart = "bu"
        case .brightnessDown:
            keyPart = "bd"
        }
        return "\(modifiersRawValue):\(keyPart)"
    }

    init?(encoded: String) {
        let parts = encoded.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let raw = UInt(parts[0]) else { return nil }
        switch parts[1] {
        case "bu":
            key = .brightnessUp
        case "bd":
            key = .brightnessDown
        default:
            guard parts[1].hasPrefix("k"), let code = UInt16(parts[1].dropFirst()) else { return nil }
            key = .keyCode(code)
        }
        modifiersRawValue = NSEvent.ModifierFlags(rawValue: raw).intersection(Self.relevantModifiers).rawValue
    }

    // MARK: Display

    var displayString: String {
        var text = ""
        if modifiers.contains(.control) { text += "⌃" }
        if modifiers.contains(.option) { text += "⌥" }
        if modifiers.contains(.shift) { text += "⇧" }
        if modifiers.contains(.command) { text += "⌘" }
        return text + keyName
    }

    var keyName: String {
        switch key {
        case .brightnessUp:
            "Brightness Up"
        case .brightnessDown:
            "Brightness Down"
        case .keyCode(let code):
            Self.keyNames[code] ?? "Key \(code)"
        }
    }

    /// Names for the keys people are likely to record, on a US layout.
    private static let keyNames: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
        106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
        126: "↑", 125: "↓", 123: "←", 124: "→", 49: "Space", 36: "Return", 48: "Tab", 51: "Delete",
        53: "Esc", 116: "Page Up", 121: "Page Down", 115: "Home", 119: "End",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        27: "-", 24: "=", 33: "[", 30: "]", 42: "\\", 41: ";", 39: "'", 43: ",", 47: ".", 44: "/", 50: "`",
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I", 38: "J", 40: "K",
        37: "L", 46: "M", 45: "N", 31: "O", 35: "P", 12: "Q", 15: "R", 1: "S", 17: "T", 32: "U",
        9: "V", 13: "W", 7: "X", 16: "Y", 6: "Z",
    ]

    // MARK: Matching

    /// The brightness media keys as reported in `NSEvent.data1` of a
    /// system-defined event (`NX_KEYTYPE_BRIGHTNESS_UP` / `_DOWN`).
    static let brightnessUpMediaKey = 2
    static let brightnessDownMediaKey = 3

    func matches(keyCode: UInt16, modifiers eventModifiers: NSEvent.ModifierFlags) -> Bool {
        guard case .keyCode(let code) = key else { return false }
        return code == keyCode && eventModifiers.intersection(Self.relevantModifiers) == modifiers
    }

    func matches(mediaKey: Int, modifiers eventModifiers: NSEvent.ModifierFlags) -> Bool {
        switch key {
        case .brightnessUp:
            mediaKey == Self.brightnessUpMediaKey
                && eventModifiers.intersection(Self.relevantModifiers) == modifiers
        case .brightnessDown:
            mediaKey == Self.brightnessDownMediaKey
                && eventModifiers.intersection(Self.relevantModifiers) == modifiers
        case .keyCode:
            false
        }
    }

    /// Builds a shortcut from a key event captured by the recorder; `nil` for
    /// a bare modifier or an unusable key. Ordinary keys need ⌃, ⌥, or ⌘ so a
    /// stray keystroke cannot become a system-wide shortcut; function keys
    /// and the brightness keys may stand alone.
    static func from(event: NSEvent) -> KeyboardShortcutSpec? {
        let modifiers = event.modifierFlags.intersection(relevantModifiers)
        switch event.type {
        case .keyDown:
            let hasStrongModifier = !modifiers.intersection([.control, .option, .command]).isEmpty
            guard hasStrongModifier || functionKeyCodes.contains(event.keyCode) else { return nil }
            return KeyboardShortcutSpec(key: .keyCode(event.keyCode), modifiers: modifiers)
        case .systemDefined:
            guard event.subtype.rawValue == 8 else { return nil }
            let mediaKey = Int((event.data1 & 0xFFFF_0000) >> 16)
            let isDown = ((event.data1 & 0xFF00) >> 8) == 0xA
            guard isDown else { return nil }
            if mediaKey == brightnessUpMediaKey {
                return KeyboardShortcutSpec(key: .brightnessUp, modifiers: modifiers)
            }
            if mediaKey == brightnessDownMediaKey {
                return KeyboardShortcutSpec(key: .brightnessDown, modifiers: modifiers)
            }
            return nil
        default:
            return nil
        }
    }
}
