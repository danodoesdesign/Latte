import AppKit
import Testing

@testable import LatteUI

@Suite("Menu bar symbols")
struct MenuBarSymbolTests {
    @Test("Names are validated against SF Symbols")
    func names() {
        #expect(MenuBarSymbol(userInput: " cup.and.saucer ") == .name("cup.and.saucer"))
        #expect(MenuBarSymbol(userInput: "not.a.real.symbol.name") == nil)
        #expect(MenuBarSymbol(userInput: "   ") == nil)
    }

    @Test("A glyph pasted from the SF Symbols app is kept as a glyph")
    func pastedGlyph() throws {
        let glyph = String(try #require(Unicode.Scalar(0x100_000)))
        #expect(MenuBarSymbol(userInput: glyph) == .glyph(glyph))
        let encoded = MenuBarSymbol.glyph(glyph).encoded
        #expect(MenuBarSymbol(encoded: encoded) == .glyph(glyph))
        #expect(MenuBarSymbol(encoded: "display") == .name("display"))
        #expect(MenuBarSymbol(encoded: "") == nil)
    }

    @Test("Glyphs render as template images sized for the menu bar")
    func rendering() throws {
        let image = MenuBarSymbol.render(glyph: "☕︎", pointSize: 13)
        #expect(image.isTemplate)
        #expect(image.size.width >= 1 && image.size.height >= 1)
    }
}
