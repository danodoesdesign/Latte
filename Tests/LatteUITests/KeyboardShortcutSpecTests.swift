import AppKit
import Testing

@testable import LatteUI

@Suite("Keyboard shortcut specs")
struct KeyboardShortcutSpecTests {
    @Test("Specs encode and decode, keeping only real modifiers")
    func encoding() {
        let spec = KeyboardShortcutSpec(key: .keyCode(122), modifiers: [.command, .option, .numericPad])
        #expect(spec.modifiers == [.command, .option])
        #expect(KeyboardShortcutSpec(encoded: spec.encoded) == spec)
        #expect(KeyboardShortcutSpec(encoded: KeyboardShortcutSpec.defaultBrightnessUp.encoded) == .defaultBrightnessUp)
        #expect(KeyboardShortcutSpec(encoded: "garbage") == nil)
        #expect(KeyboardShortcutSpec(encoded: "0:kx") == nil)
    }

    @Test("Matching ignores device-dependent flag bits and respects the key")
    func matching() {
        let up = KeyboardShortcutSpec.defaultBrightnessUp
        let pressed: NSEvent.ModifierFlags = [.command, .option, NSEvent.ModifierFlags(rawValue: 0x100)]
        #expect(up.matches(mediaKey: KeyboardShortcutSpec.brightnessUpMediaKey, modifiers: pressed))
        #expect(!up.matches(mediaKey: KeyboardShortcutSpec.brightnessDownMediaKey, modifiers: pressed))
        #expect(!up.matches(mediaKey: KeyboardShortcutSpec.brightnessUpMediaKey, modifiers: [.command]))
        let f1 = KeyboardShortcutSpec(key: .keyCode(122), modifiers: [.control])
        #expect(f1.matches(keyCode: 122, modifiers: [.control, .function]))
        #expect(!f1.matches(keyCode: 120, modifiers: [.control]))
    }

    @Test("The recorder decodes a brightness media key event and refuses a bare letter")
    func recorderEvents() throws {
        // NX_KEYTYPE_BRIGHTNESS_UP (2) in the high word, key-down state 0x0A in bits 8–15.
        let data1 = (2 << 16) | (0x0A << 8)
        let media = try #require(
            NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: [.command, .option],
                timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: 0
            ))
        #expect(KeyboardShortcutSpec.from(event: media) == .defaultBrightnessUp)

        let bare = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0
            ))
        #expect(KeyboardShortcutSpec.from(event: bare) == nil)

        let chord = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [.command, .shift], timestamp: 0, windowNumber: 0,
                context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0
            ))
        #expect(KeyboardShortcutSpec.from(event: chord)?.displayString == "⇧⌘A")
    }
}
