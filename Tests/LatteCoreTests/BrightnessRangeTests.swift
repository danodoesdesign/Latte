import Foundation
import Testing

@testable import LatteCore

@Suite("Brightness range and profiles")
struct BrightnessRangeTests {
    // Synthetic light levels exercise the maths independently of real panels.
    private static let mac = BrightnessProfileCatalog.MacDisplay(
        id: "mac", name: "Test Mac", modelIdentifiers: ["Test1,1"], minNits: 10, maxNits: 1_010
    )

    @Test("A 30–85 range maps the Mac scale onto the Espresso with clamped tails")
    func mapping() {
        let range = BrightnessRange(macMinPercent: 30, macMaxPercent: 85)
        #expect(range.espressoFraction(forMacPercent: 0) == 0)
        #expect(range.espressoFraction(forMacPercent: 30) == 0)
        #expect(abs(range.espressoFraction(forMacPercent: 57.5) - 0.5) < 0.0001)
        #expect(range.espressoFraction(forMacPercent: 85) == 1)
        #expect(range.espressoFraction(forMacPercent: 100) == 1)
        #expect(abs(range.macPercent(forEspressoFraction: 0.5) - 57.5) < 0.0001)
    }

    @Test("Checkpoints keep their order and minimum span")
    func clamping() {
        let inverted = BrightnessRange(macMinPercent: 90, macMaxPercent: 20)
        #expect(inverted.macMaxPercent - inverted.macMinPercent >= BrightnessRange.minimumSpan)
        #expect(inverted.macMaxPercent <= 100)
        #expect(BrightnessRange(encoded: "30,85") == BrightnessRange(macMinPercent: 30, macMaxPercent: 85))
        #expect(BrightnessRange(encoded: "nonsense") == nil)
    }

    @Test("A calibration needs the minimum at least the minimum span below the maximum, and rounds")
    func calibrated() {
        #expect(
            BrightnessRange.calibrated(macMinPercent: 28.4, macMaxPercent: 90.6)
                == BrightnessRange(macMinPercent: 28, macMaxPercent: 91))
        #expect(BrightnessRange.calibrated(macMinPercent: 0, macMaxPercent: 100) == .full)
        #expect(BrightnessRange.calibrated(macMinPercent: 89, macMaxPercent: 91) == nil)
        #expect(BrightnessRange.calibrated(macMinPercent: 91, macMaxPercent: 91) == nil)
        #expect(BrightnessRange.calibrated(macMinPercent: 95, macMaxPercent: 60) == nil)
        #expect(BrightnessRange.calibrated(macMinPercent: .nan, macMaxPercent: 60) == nil)
    }

    @Test("The slider curve turns nits into percentages: half the light is well past half way")
    func sliderCurve() {
        let catalog = BrightnessProfileCatalog(sliderCurveExponent: 2.2, macDisplays: [Self.mac], espressoDisplays: [])
        // (510 - 10) / 1000 = 0.5 of the light, at 0.5^(1/2.2) = 73% of the slider.
        #expect(abs(catalog.macPercent(forNits: 510, on: Self.mac) - 72.97) < 0.05)
        #expect(catalog.macPercent(forNits: 10, on: Self.mac) == 0)
        #expect(catalog.macPercent(forNits: 1, on: Self.mac) == 0)
        #expect(catalog.macPercent(forNits: 1_010, on: Self.mac) == 100)
        #expect(catalog.macPercent(forNits: 1_110, on: Self.mac) == 100)
        let linear = BrightnessProfileCatalog(sliderCurveExponent: 1, macDisplays: [Self.mac], espressoDisplays: [])
        #expect(abs(linear.macPercent(forNits: 510, on: Self.mac) - 50) < 0.0001)
    }

    @Test("Checkpoints are derived from the two panels' nits, and unknown displays get the full range")
    func derivedRange() {
        let espresso = BrightnessProfileCatalog.EspressoDisplay(
            id: "Panel", name: "Test panel", minNits: 110, maxNits: 810
        )
        let catalog = BrightnessProfileCatalog(
            sliderCurveExponent: 2.2, macDisplays: [Self.mac], espressoDisplays: [espresso]
        )
        let range = catalog.defaultRange(mac: Self.mac, espresso: espresso)
        // 1/10 and 8/10 of the light, on the 2.2 curve.
        #expect(abs(range.macMinPercent - 35.11) < 0.2)
        #expect(abs(range.macMaxPercent - 90.35) < 0.2)
        #expect(catalog.defaultRange(mac: nil, espresso: espresso) == .full)
        #expect(catalog.defaultRange(mac: Self.mac, espresso: nil) == .full)

        // A panel brighter than the Mac at both ends spans the whole slider.
        let bright = BrightnessProfileCatalog.EspressoDisplay(id: "x", name: "Bright", minNits: 1, maxNits: 2_000)
        #expect(catalog.defaultRange(mac: Self.mac, espresso: bright) == .full)
    }

    @Test("A fresh installation has no matches and uses the full range")
    func noBundledProfiles() {
        let catalog = BrightnessProfileCatalog.empty
        let mac = catalog.macDisplay(modelIdentifier: "Fixture1,1", pixelWidth: 1024, pixelHeight: 768)
        let panel = catalog.espressoDisplay(edidName: "Fixture")
        #expect(mac == nil)
        #expect(panel == nil)
        #expect(catalog.defaultRange(mac: mac, espresso: panel) == .full)
    }

    @Test("Built-ins match by model, externals by name, and the newest same-size entry is the fallback")
    func fallbacks() throws {
        let iMac = BrightnessProfileCatalog.MacDisplay(
            id: "desktop", name: "Test desktop", modelIdentifiers: ["Test20,1"],
            pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: true, minNits: 10, maxNits: 1_010
        )
        let studio = BrightnessProfileCatalog.MacDisplay(
            id: "test-display", name: "Test display", productNames: ["Test display"],
            pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: false, minNits: 11, maxNits: 1_011
        )
        let studioXDR = BrightnessProfileCatalog.MacDisplay(
            id: "test-display-xdr", name: "Test display XDR", productNames: ["Test display XDR"],
            pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: false, minNits: 13, maxNits: 1_013
        )
        let catalog = BrightnessProfileCatalog(macDisplays: [iMac, studio, studioXDR], espressoDisplays: [])

        let byModel = catalog.macDisplay(modelIdentifier: "Test20,1", pixelWidth: 5_120, pixelHeight: 2_880)
        #expect(byModel?.id == "desktop")

        let byName = catalog.macDisplay(
            modelIdentifier: "Host14,13", productName: " test display ",
            pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: false
        )
        #expect(byName?.id == "test-display", "whole-name, case-insensitive match; a prefix is not enough")
        let byLongerName = catalog.macDisplay(
            modelIdentifier: "Host14,13", productName: "Test display XDR",
            pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: false
        )
        #expect(byLongerName?.id == "test-display-xdr")

        let unnamedExternal = catalog.macDisplay(
            modelIdentifier: "Host14,13", productName: nil, pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: false
        )
        #expect(unnamedExternal?.id == "test-display-xdr", "newest same-size external wins")
        let unknownBuiltIn = catalog.macDisplay(
            modelIdentifier: "Other99,1", productName: "Test display",
            pixelWidth: 5_120, pixelHeight: 2_880, isBuiltIn: true
        )
        #expect(unknownBuiltIn?.id == "desktop", "a built-in never matches an external entry, even by name")
        #expect(catalog.macDisplay(modelIdentifier: "Other99,1", pixelWidth: 1, pixelHeight: 1) == nil)
    }

    @Test("A local profile can supply both displays without a built-in catalogue")
    func localProfilesOnly() throws {
        let supplied = BrightnessProfileCatalog(
            macDisplays: [Self.mac],
            espressoDisplays: [.init(id: "Fixture", name: "Fixture", minNits: 20, maxNits: 520)]
        )
        let data = try JSONEncoder().encode(supplied)
        let local = try JSONDecoder().decode(BrightnessProfileCatalog.self, from: data)
        let catalog = BrightnessProfileCatalog.empty.merging(local)
        let mac = try #require(catalog.macDisplay(modelIdentifier: "Test1,1", pixelWidth: nil, pixelHeight: nil))
        let panel = try #require(catalog.espressoDisplay(edidName: "Fixture"))
        #expect(catalog.defaultRange(mac: mac, espresso: panel) != .full)
    }

    @Test("Longer Espresso codes win over their prefixes")
    func prefixResolution() {
        let catalog = BrightnessProfileCatalog(
            macDisplays: [],
            espressoDisplays: [
                .init(id: "Panel", name: "Test panel", minNits: 14, maxNits: 214),
                .init(id: "PanelT", name: "Test panel touch", minNits: 14, maxNits: 214),
            ]
        )
        #expect(catalog.espressoDisplay(edidName: "PanelT(2022)")?.id == "PanelT")
        #expect(catalog.espressoDisplay(edidName: "Panel(2024)")?.id == "Panel")
    }

    @Test("A second catalogue overrides matching entries and the curve")
    func merging() {
        let base = BrightnessProfileCatalog(
            sliderCurveExponent: 2.2,
            macDisplays: [.init(id: "m", name: "Base", modelIdentifiers: ["X1,1"], minNits: 10, maxNits: 1_010)],
            espressoDisplays: [.init(id: "Panel", name: "Test panel", minNits: 110, maxNits: 810)]
        )
        let overrides = BrightnessProfileCatalog(
            sliderCurveExponent: 1.8,
            macDisplays: [.init(id: "m", name: "Renamed", modelIdentifiers: ["X1,1"], minNits: 12, maxNits: 1_012)],
            espressoDisplays: []
        )
        let merged = base.merging(overrides)
        #expect(merged.macDisplays.count == 1)
        #expect(merged.macDisplays.first?.name == "Renamed")
        #expect(merged.sliderCurveExponent == 1.8)
        #expect(merged.espressoDisplays.count == 1)
    }

    @Test("A file without a curve exponent or the optional entry fields decodes with defaults")
    func decodingDefaults() throws {
        let data = Data(
            #"{"macDisplays": [{"id": "m", "name": "M", "minNits": 1, "maxNits": 2}], "espressoDisplays": []}"#.utf8
        )
        let catalog = try JSONDecoder().decode(BrightnessProfileCatalog.self, from: data)
        #expect(catalog.sliderCurveExponent == BrightnessProfileCatalog.defaultSliderCurveExponent)
        let mac = try #require(catalog.macDisplays.first)
        #expect(mac.isBuiltIn && mac.modelIdentifiers.isEmpty && mac.productNames.isEmpty && mac.source == nil)
    }
}
