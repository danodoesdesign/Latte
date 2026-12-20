import AppKit
import SwiftUI

/// What Latte draws in the menu bar: an SF Symbol by name, or a symbol glyph
/// pasted straight from the SF Symbols app ("Copy Symbol" puts the private-use
/// character on the pasteboard rather than the name).
public enum MenuBarSymbol: Equatable {
    case name(String)
    case glyph(String)

    /// A symbol name or a pasted glyph; whitespace is ignored. Names are
    /// checked against the system's symbol catalogue.
    init?(userInput: String) {
        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let glyph = trimmed.unicodeScalars.first(where: Self.isSymbolGlyph) {
            self = .glyph(String(glyph))
        } else if NSImage(systemSymbolName: trimmed, accessibilityDescription: nil) != nil {
            self = .name(trimmed)
        } else {
            return nil
        }
    }

    init?(encoded: String) {
        if encoded.hasPrefix("glyph:") {
            let glyph = String(encoded.dropFirst("glyph:".count))
            guard !glyph.isEmpty else { return nil }
            self = .glyph(glyph)
        } else if !encoded.isEmpty {
            self = .name(encoded)
        } else {
            return nil
        }
    }

    var encoded: String {
        switch self {
        case .name(let name):
            name
        case .glyph(let glyph):
            "glyph:\(glyph)"
        }
    }

    /// SF Symbols live in the Supplementary Private Use Area-B and the BMP
    /// private-use block.
    private static func isSymbolGlyph(_ scalar: Unicode.Scalar) -> Bool {
        (0x100000...0x10FFFD).contains(scalar.value) || (0xE000...0xF8FF).contains(scalar.value)
    }

    /// A template image for the menu bar. Glyphs are drawn with the system
    /// font, which carries the SF Symbols glyphs.
    public var image: Image {
        switch self {
        case .name(let name):
            Image(systemName: name)
        case .glyph(let glyph):
            Image(nsImage: Self.render(glyph: glyph, pointSize: 13))
        }
    }

    static func render(glyph: String, pointSize: CGFloat) -> NSImage {
        let attributed = NSAttributedString(
            string: glyph,
            attributes: [
                .font: NSFont.systemFont(ofSize: pointSize, weight: .regular), .foregroundColor: NSColor.black,
            ]
        )
        var size = attributed.size()
        size.width = ceil(max(size.width, 1))
        size.height = ceil(max(size.height, 1))
        let image = NSImage(size: size, flipped: false) { _ in
            attributed.draw(at: .zero)
            return true
        }
        image.isTemplate = true
        return image
    }
}
