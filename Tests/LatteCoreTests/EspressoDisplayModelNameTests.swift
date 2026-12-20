import Testing

@testable import LatteCore

@Suite("Espresso model names")
struct EspressoDisplayModelNameTests {
    @Test(
        "EDID product codes map to marketing names",
        arguments: [
            ("eD17P(2023)", "Espresso 17 Pro"),
            ("eD15P", "Espresso 15 Pro"),
            ("ed13T", "Espresso 13 Touch"),
            ("eD15T (2022)", "Espresso 15 Touch"),
            ("eD15NT", "Espresso 15"),
            ("eD13", "Espresso 13"),
            ("eD15(2024)", "Espresso 15"),
            ("eD15L", "Espresso 15 L"),
        ]
    )
    func mapsKnownCodes(pair: (String, String)) {
        #expect(EspressoDisplayModelName.marketingName(forEDIDName: pair.0) == pair.1)
    }

    @Test("Names outside the scheme are left alone")
    func rejectsUnknownNames() {
        #expect(EspressoDisplayModelName.marketingName(forEDIDName: "Espresso Display") == nil)
        #expect(EspressoDisplayModelName.marketingName(forEDIDName: "DELL U2723QE") == nil)
        #expect(EspressoDisplayModelName.marketingName(forEDIDName: "eDX17") == nil)
        #expect(EspressoDisplayModelName.marketingName(forEDIDName: "Espresso") == nil)
    }
}
