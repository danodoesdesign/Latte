import Foundation

/// Optional display profiles for deriving brightness checkpoints from a local file.
public struct BrightnessProfileCatalog: Codable, Sendable, Equatable {
    public struct MacDisplay: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        /// `hw.model` values, for example `MacBookPro18,1`. Empty for an
        /// external Apple display, which is matched by name instead.
        public var modelIdentifiers: [String]
        /// The names macOS reports for an external Apple display (what
        /// `NSScreen.localizedName` returns), for example `Studio Display`.
        /// Compared whole and case-insensitively, so `Studio Display` and
        /// `Studio Display XDR`, which share a pixel size, stay apart.
        public var productNames: [String]
        /// Native pixel size, the fallback when neither identifier matches.
        public var pixelWidth: Int?
        public var pixelHeight: Int?
        /// Whether this is a built-in panel. A 27-inch iMac and a Studio
        /// Display share a pixel size; this tells them apart.
        public var isBuiltIn: Bool
        /// Backlight at the lowest slider step that is still on, and at 100%
        /// with automatic brightness off. Apple's "outdoor" figures need the
        /// ambient light sensor and are more than the slider reaches indoors.
        public var minNits: Double
        public var maxNits: Double
        /// Optional provenance for a locally supplied profile.
        public var source: String?

        public init(
            id: String,
            name: String,
            modelIdentifiers: [String] = [],
            productNames: [String] = [],
            pixelWidth: Int? = nil,
            pixelHeight: Int? = nil,
            isBuiltIn: Bool = true,
            minNits: Double,
            maxNits: Double,
            source: String? = nil
        ) {
            self.id = id
            self.name = name
            self.modelIdentifiers = modelIdentifiers
            self.productNames = productNames
            self.pixelWidth = pixelWidth
            self.pixelHeight = pixelHeight
            self.isBuiltIn = isBuiltIn
            self.minNits = minNits
            self.maxNits = maxNits
            self.source = source
        }

        private enum CodingKeys: String, CodingKey {
            case id, name, modelIdentifiers, productNames, pixelWidth, pixelHeight, isBuiltIn, minNits, maxNits,
                source
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            name = try container.decode(String.self, forKey: .name)
            modelIdentifiers = try container.decodeIfPresent([String].self, forKey: .modelIdentifiers) ?? []
            productNames = try container.decodeIfPresent([String].self, forKey: .productNames) ?? []
            pixelWidth = try container.decodeIfPresent(Int.self, forKey: .pixelWidth)
            pixelHeight = try container.decodeIfPresent(Int.self, forKey: .pixelHeight)
            isBuiltIn = try container.decodeIfPresent(Bool.self, forKey: .isBuiltIn) ?? true
            minNits = try container.decode(Double.self, forKey: .minNits)
            maxNits = try container.decode(Double.self, forKey: .maxNits)
            source = try container.decodeIfPresent(String.self, forKey: .source)
        }
    }

    public struct EspressoDisplay: Codable, Sendable, Equatable, Identifiable {
        /// The EDID code prefix, for example `eD17P`.
        public var id: String
        public var name: String
        public var minNits: Double
        public var maxNits: Double
        public var source: String?

        public init(id: String, name: String, minNits: Double, maxNits: Double, source: String? = nil) {
            self.id = id
            self.name = name
            self.minNits = minNits
            self.maxNits = maxNits
            self.source = source
        }
    }

    /// How the Mac's brightness slider maps to nits. macOS brightness is
    /// perceptual, not linear: nits rise roughly as the slider position raised
    /// to this power, so half way is far less than half the light. 2.2 is the
    /// usual figure for backlight sliders and matched a by-eye comparison of a
    /// MacBook Pro 16-inch (2024) with an Espresso 17 Pro.
    public var sliderCurveExponent: Double
    /// Oldest first. When only the pixel size matches, the newest entry wins,
    /// because a Mac the catalogue does not know is most likely newer than it.
    public var macDisplays: [MacDisplay]
    public var espressoDisplays: [EspressoDisplay]

    public static let defaultSliderCurveExponent = 2.2

    public init(
        sliderCurveExponent: Double = BrightnessProfileCatalog.defaultSliderCurveExponent,
        macDisplays: [MacDisplay],
        espressoDisplays: [EspressoDisplay]
    ) {
        self.sliderCurveExponent = sliderCurveExponent
        self.macDisplays = macDisplays
        self.espressoDisplays = espressoDisplays
    }

    private enum CodingKeys: String, CodingKey {
        case sliderCurveExponent, macDisplays, espressoDisplays
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sliderCurveExponent =
            try container.decodeIfPresent(Double.self, forKey: .sliderCurveExponent)
            ?? Self.defaultSliderCurveExponent
        macDisplays = try container.decodeIfPresent([MacDisplay].self, forKey: .macDisplays) ?? []
        espressoDisplays = try container.decodeIfPresent([EspressoDisplay].self, forKey: .espressoDisplays) ?? []
    }

    public static let empty = BrightnessProfileCatalog(macDisplays: [], espressoDisplays: [])

    public static func load(from url: URL) throws -> BrightnessProfileCatalog {
        try JSONDecoder().decode(BrightnessProfileCatalog.self, from: Data(contentsOf: url))
    }

    /// Later entries replace matching IDs and supply the curve exponent.
    public func merging(_ overrides: BrightnessProfileCatalog) -> BrightnessProfileCatalog {
        var result = self
        result.sliderCurveExponent = overrides.sliderCurveExponent
        for mac in overrides.macDisplays {
            result.macDisplays.removeAll { $0.id == mac.id }
            result.macDisplays.append(mac)
        }
        for espresso in overrides.espressoDisplays {
            result.espressoDisplays.removeAll { $0.id == espresso.id }
            result.espressoDisplays.append(espresso)
        }
        return result
    }

    /// The main display's entry: by model identifier for a built-in panel, by
    /// product name for an external one, otherwise the newest entry of the
    /// same kind with the same pixel size.
    public func macDisplay(
        modelIdentifier: String?,
        productName: String? = nil,
        pixelWidth: Int?,
        pixelHeight: Int?,
        isBuiltIn: Bool = true
    ) -> MacDisplay? {
        if isBuiltIn, let modelIdentifier,
            let byModel = macDisplays.first(where: { mac in
                mac.isBuiltIn && mac.modelIdentifiers.contains { Self.same($0, modelIdentifier) }
            })
        {
            return byModel
        }
        if !isBuiltIn, let productName,
            let byName = macDisplays.first(where: { mac in
                !mac.isBuiltIn && mac.productNames.contains { Self.same($0, productName) }
            })
        {
            return byName
        }
        guard let pixelWidth, let pixelHeight else { return nil }
        return macDisplays.last {
            $0.isBuiltIn == isBuiltIn && $0.pixelWidth == pixelWidth && $0.pixelHeight == pixelHeight
        }
    }

    private static func same(_ lhs: String, _ rhs: String) -> Bool {
        lhs.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(rhs.trimmingCharacters(in: .whitespaces))
            == .orderedSame
    }

    public func espressoDisplay(edidName: String) -> EspressoDisplay? {
        let lowered = edidName.lowercased()
        return
            espressoDisplays
            .filter { lowered.hasPrefix($0.id.lowercased()) }
            .max { $0.id.count < $1.id.count }
    }

    /// The Mac slider percentage at which the Mac's backlight equals `nits`,
    /// following the slider curve. Below the Mac's floor gives 0, above its
    /// ceiling gives 100.
    public func macPercent(forNits nits: Double, on mac: MacDisplay) -> Double {
        let span = mac.maxNits - mac.minNits
        guard span > 0 else { return nits >= mac.maxNits ? 100 : 0 }
        let fraction = min(max((nits - mac.minNits) / span, 0), 1)
        let exponent = sliderCurveExponent > 0 ? sliderCurveExponent : Self.defaultSliderCurveExponent
        return pow(fraction, 1 / exponent) * 100
    }

    /// The checkpoints for a combination: the Mac percentages at which its
    /// backlight matches the Espresso's floor and ceiling. Unknown displays
    /// get the full range, which the user can then narrow by hand.
    public func defaultRange(mac: MacDisplay?, espresso: EspressoDisplay?) -> BrightnessRange {
        guard let mac, let espresso else { return .full }
        return BrightnessRange(
            macMinPercent: macPercent(forNits: espresso.minNits, on: mac),
            macMaxPercent: macPercent(forNits: espresso.maxNits, on: mac)
        )
    }
}
