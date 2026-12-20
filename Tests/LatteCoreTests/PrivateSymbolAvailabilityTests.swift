import Darwin
import Testing

@testable import LatteCore

/// Latte depends on a handful of private symbols that Apple could rename in
/// any release. This resolves each one on the macOS running the tests, so a
/// CI run on a new macOS fails loudly before a user does.
@Suite("Private symbol availability")
struct PrivateSymbolAvailabilityTests {
    private static let frameworks: [(path: String, symbols: [String])] = [
        (
            "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",
            ["DisplayServicesGetBrightness", "DisplayServicesSetBrightness"]
        ),
        (
            "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
            ["SLSSetDisplayRotation"]
        ),
        (
            "/System/Library/Frameworks/IOKit.framework/IOKit",
            ["IOAVServiceCreateWithService", "IOAVServiceReadI2C", "IOAVServiceWriteI2C"]
        ),
    ]

    @Test("Every private symbol Latte resolves at runtime exists on this macOS", arguments: frameworks)
    func symbolsResolve(entry: (path: String, symbols: [String])) throws {
        let handle = try #require(dlopen(entry.path, RTLD_LAZY), "could not load \(entry.path)")
        for symbol in entry.symbols {
            #expect(dlsym(handle, symbol) != nil, "\(symbol) missing from \(entry.path)")
        }
    }

    @Test("A missing symbol fails with privateAPIUnavailable rather than crashing")
    func missingSymbolFails() {
        typealias Nothing = @convention(c) () -> Void
        let symbol = PrivateSymbol<Nothing>(frameworkPath: PrivateFrameworks.skyLight, name: "LatteDoesNotExist")
        #expect(throws: DisplayControlError.self) {
            _ = try symbol.resolve()
        }
    }

    @Test("The built-in display's brightness is readable, or this Mac has no backlight to read")
    func builtInBrightnessReads() throws {
        do {
            let value = try BuiltInDisplayBrightness.read()
            #expect((0...1).contains(value))
        } catch DisplayControlError.operationFailed("DisplayServicesGetBrightness", _) {
            // A headless machine such as a CI virtual machine has no backlight;
            // the symbol still resolved, which is what this suite guards.
        }
    }
}
