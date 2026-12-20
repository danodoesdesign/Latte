import CoreFoundation
import CoreGraphics
import Darwin
import Foundation
import IOKit

public struct EspressoDisplayInfo: Sendable, Equatable {
    public let displayID: UInt32
    public let name: String
    public let vendorID: UInt32
    public let productID: UInt32
    public let serialNumber: UInt32

    public init(
        displayID: UInt32,
        name: String,
        vendorID: UInt32,
        productID: UInt32,
        serialNumber: UInt32
    ) {
        self.displayID = displayID
        self.name = name
        self.vendorID = vendorID
        self.productID = productID
        self.serialNumber = serialNumber
    }
}

/// Apple-silicon DDC/CI transport backed by macOS's DCP AV service.
///
/// The actor is the serialization boundary for the monitor's request/reply
/// protocol. Its synchronous actor-isolated methods are still awaited by
/// callers outside the actor, while keeping a Get-VCP write and its reply read
/// from being interleaved by actor reentrancy.
public actor AppleSiliconDDC {
    private static let espressoVendorID: UInt32 = 0x1670  // PNP "ESP"
    private static let replyByteCount = 11
    private static let ddcQuietPeriodMicroseconds: useconds_t = 50_000

    private var ioAVFunctions: IOAVFunctions?
    private var connection: IOAVConnection?
    private var currentDisplay: EspressoDisplayInfo?

    public init() {}

    /// Discovers the Espresso by EDID-derived Core Graphics identity and maps
    /// it to the corresponding `dispextN` DCP service. No DDC command is sent.
    @discardableResult
    public func connect() throws -> EspressoDisplayInfo {
        closeConnection()

        let functions = try IOAVFunctions()
        let candidates = try Self.onlineEspressoDisplays()

        guard let candidate = candidates.first else {
            throw DisplayControlError.noEspressoDisplay
        }
        guard candidates.count == 1 else {
            throw DisplayControlError.ambiguousEspressoDisplays(candidates.count)
        }

        guard let framebuffer = Self.copyFramebuffer(matching: candidate) else {
            throw DisplayControlError.framebufferMappingUnavailable
        }
        defer { IOObjectRelease(framebuffer.service) }

        guard let service = Self.copyDCPAVService(forExternalPort: framebuffer.externalPort) else {
            throw DisplayControlError.dcpAVServiceUnavailable(
                port: framebuffer.externalPort
            )
        }

        guard let avService = functions.createWithService(nil, service) else {
            IOObjectRelease(service)
            throw DisplayControlError.ioAVServiceCreationFailed
        }

        let info = EspressoDisplayInfo(
            displayID: candidate.displayID,
            name: framebuffer.productName ?? "Espresso Display",
            vendorID: candidate.vendorID,
            productID: candidate.productID,
            serialNumber: candidate.serialNumber
        )

        ioAVFunctions = functions
        connection = IOAVConnection(dcpAVService: service, ioAVService: avService)
        currentDisplay = info
        return info
    }

    public func disconnect() {
        closeConnection()
    }

    public func readVCP(_ code: UInt8) throws -> DDCVCPValue {
        guard let functions = ioAVFunctions, let service = connection?.ioAVService else {
            throw DisplayControlError.noEspressoDisplay
        }

        let request = DDCProtocol.getVCPRequest(code: code)
        let writeResult = request.withUnsafeBytes { bytes in
            functions.writeI2C(
                service,
                DDCProtocol.displayI2CAddress,
                DDCProtocol.hostDataAddress,
                bytes.baseAddress,
                UInt32(bytes.count)
            )
        }
        usleep(Self.ddcQuietPeriodMicroseconds)
        try Self.check(writeResult, operation: "DDC Get VCP request")

        var reply = [UInt8](repeating: 0, count: Self.replyByteCount)
        let readResult = reply.withUnsafeMutableBytes { bytes in
            functions.readI2C(
                service,
                DDCProtocol.displayI2CAddress,
                0,
                bytes.baseAddress,
                UInt32(bytes.count)
            )
        }
        // Espresso's helper waits another 50 ms after the read. Keeping both
        // waits synchronous is intentional: suspending would let another actor
        // call interleave with this request/reply transaction or its required
        // post-read quiet period.
        usleep(Self.ddcQuietPeriodMicroseconds)
        try Self.check(readResult, operation: "DDC Get VCP reply")

        return try DDCProtocol.parseVCPReply(reply, expectedCode: code)
    }

    func writeVCP(_ code: UInt8, value: UInt16) throws {
        guard let functions = ioAVFunctions, let service = connection?.ioAVService else {
            throw DisplayControlError.noEspressoDisplay
        }

        let request = DDCProtocol.setVCPRequest(code: code, value: value)
        let result = request.withUnsafeBytes { bytes in
            functions.writeI2C(
                service,
                DDCProtocol.displayI2CAddress,
                DDCProtocol.hostDataAddress,
                bytes.baseAddress,
                UInt32(bytes.count)
            )
        }
        // The monitor needs the same post-write settling interval used by
        // Espresso before a follow-up Get-VCP or Set-VCP command.
        usleep(Self.ddcQuietPeriodMicroseconds)
        try Self.check(result, operation: "DDC Set VCP request")
    }

    private func closeConnection() {
        currentDisplay = nil
        connection = nil
        ioAVFunctions = nil
    }

    private static func check(_ result: IOReturn, operation: String) throws {
        guard result == kIOReturnSuccess else {
            throw DisplayControlError.operationFailed(operation, result)
        }
    }
}

private extension AppleSiliconDDC {
    struct DisplayCandidate {
        let displayID: CGDirectDisplayID
        let vendorID: UInt32
        let productID: UInt32
        let serialNumber: UInt32
    }

    struct FramebufferMatch {
        let service: io_service_t
        let externalPort: Int
        let productName: String?
    }

    static func onlineEspressoDisplays() throws -> [DisplayCandidate] {
        var count: UInt32 = 0
        var result = CGGetOnlineDisplayList(0, nil, &count)
        guard result == .success else {
            throw DisplayControlError.operationFailed(
                "CGGetOnlineDisplayList",
                result.rawValue
            )
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(count))
        result = CGGetOnlineDisplayList(count, &displayIDs, &count)
        guard result == .success else {
            throw DisplayControlError.operationFailed(
                "CGGetOnlineDisplayList",
                result.rawValue
            )
        }

        return displayIDs.prefix(Int(count)).compactMap { displayID in
            guard CGDisplayIsBuiltin(displayID) == 0 else { return nil }

            let vendorID = CGDisplayVendorNumber(displayID)
            guard vendorID == espressoVendorID else { return nil }

            return DisplayCandidate(
                displayID: displayID,
                vendorID: vendorID,
                productID: CGDisplayModelNumber(displayID),
                serialNumber: CGDisplaySerialNumber(displayID)
            )
        }
    }

    static func copyFramebuffer(matching display: DisplayCandidate) -> FramebufferMatch? {
        // Intel-era systems can expose AppleCLCD2; current Apple silicon uses
        // IOMobileFramebufferShim. Checking both mirrors Espresso's helper.
        for className in ["AppleCLCD2", "IOMobileFramebufferShim"] {
            guard let matching = IOServiceMatching(className) else { continue }

            var iterator: io_iterator_t = 0
            guard
                IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
                    == kIOReturnSuccess
            else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            while case let service = IOIteratorNext(iterator), service != 0 {
                guard
                    let attributes = productAttributes(of: service),
                    attributesMatch(attributes, display: display),
                    let externalPort = externalPortNumber(for: service)
                else {
                    IOObjectRelease(service)
                    continue
                }

                return FramebufferMatch(
                    service: service,
                    externalPort: externalPort,
                    productName: attributes["ProductName"] as? String
                )
            }
        }

        return nil
    }

    static func copyDCPAVService(forExternalPort expectedPort: Int) -> io_service_t? {
        guard let matching = IOServiceMatching("DCPAVServiceProxy") else { return nil }

        var iterator: io_iterator_t = 0
        guard
            IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
                == kIOReturnSuccess
        else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var externalServices: [(service: io_service_t, port: Int?)] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            guard stringProperty("Location", of: service)?.lowercased() == "external" else {
                IOObjectRelease(service)
                continue
            }

            externalServices.append(
                (service: service, port: dcpAVExternalPortNumber(for: service))
            )
        }

        let selected: io_service_t?
        if let exact = externalServices.first(where: { $0.port == expectedPort }) {
            selected = exact.service
        } else if externalServices.count == 1 {
            // Some macOS builds omit the parent role/name. Falling back is safe
            // only when there is exactly one external DCPAV service.
            selected = externalServices[0].service
        } else {
            selected = nil
        }

        for candidate in externalServices where candidate.service != selected {
            IOObjectRelease(candidate.service)
        }
        return selected
    }

    static func productAttributes(of service: io_service_t) -> NSDictionary? {
        if let displayAttributes = property("DisplayAttributes", of: service) as? NSDictionary,
            let productAttributes = displayAttributes["ProductAttributes"] as? NSDictionary
        {
            return productAttributes
        }
        return property("ProductAttributes", of: service) as? NSDictionary
    }

    static func attributesMatch(
        _ attributes: NSDictionary,
        display: DisplayCandidate
    ) -> Bool {
        let legacyVendorID = uint32(attributes["LegacyManufacturerID"])
        let manufacturerID = attributes["ManufacturerID"] as? String
        let productID = uint32(attributes["ProductID"])
        let serialNumber = uint32(attributes["SerialNumber"])

        guard legacyVendorID == display.vendorID || manufacturerID == "ESP" else {
            return false
        }
        guard productID == nil || productID == 0 || productID == display.productID else {
            return false
        }
        guard
            display.serialNumber == 0
                || serialNumber == nil
                || serialNumber == 0
                || serialNumber == display.serialNumber
        else {
            return false
        }
        return true
    }

    static func externalPortNumber(for service: io_service_t) -> Int? {
        for key in ["IONameMatched", "IONameMatch", "role"] {
            if let value = property(key, of: service),
                let port = externalPortNumber(in: value)
            {
                return port
            }
        }
        return externalPortNumber(in: registryPath(of: service))
    }

    static func dcpAVExternalPortNumber(for service: io_service_t) -> Int? {
        var parent: io_registry_entry_t = 0
        guard
            IORegistryEntryGetParentEntry(service, kIOServicePlane, &parent)
                == kIOReturnSuccess
        else {
            return nil
        }
        defer { IOObjectRelease(parent) }

        for key in ["role", "interface-name", "IONameMatched"] {
            if let value = property(key, of: parent),
                let port = externalPortNumber(in: value)
            {
                return port
            }
        }
        return externalPortNumber(in: registryPath(of: parent))
    }

    static func externalPortNumber(in value: Any?) -> Int? {
        if let string = value as? String {
            return externalPortNumber(in: string)
        }
        if let strings = value as? [String] {
            return strings.lazy.compactMap(externalPortNumber(in:)).first
        }
        if let strings = value as? NSArray {
            return strings.lazy.compactMap { externalPortNumber(in: $0 as Any) }.first
        }
        return nil
    }

    static func externalPortNumber(in text: String) -> Int? {
        let lowercase = text.lowercased()
        for marker in ["dispext", "dcpext"] {
            guard let markerRange = lowercase.range(of: marker) else { continue }
            let digits = lowercase[markerRange.upperBound...].prefix(while: \.isNumber)
            if let port = Int(digits) {
                return port
            }
        }
        return nil
    }

    static func property(_ key: String, of service: io_registry_entry_t) -> Any? {
        guard
            let value = IORegistryEntryCreateCFProperty(
                service,
                key as CFString,
                kCFAllocatorDefault,
                0
            )
        else {
            return nil
        }
        return value.takeRetainedValue()
    }

    static func stringProperty(_ key: String, of service: io_registry_entry_t) -> String? {
        property(key, of: service) as? String
    }

    static func registryPath(of service: io_registry_entry_t) -> String? {
        var path = [CChar](repeating: 0, count: 1_024)
        let result = path.withUnsafeMutableBufferPointer { buffer in
            IORegistryEntryGetPath(service, kIOServicePlane, buffer.baseAddress)
        }
        guard result == kIOReturnSuccess else { return nil }
        let bytes = path.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    static func uint32(_ value: Any?) -> UInt32? {
        switch value {
        case let number as NSNumber:
            number.uint32Value
        case let value as UInt32:
            value
        case let value as Int where value >= 0 && value <= UInt32.max:
            UInt32(value)
        default:
            nil
        }
    }
}

/// Owns the +1 IOKit and Core Foundation handles. The instance never leaves
/// `AppleSiliconDDC`; unchecked sendability only permits actor teardown to
/// release the opaque handles without exposing them across an isolation boundary.
private final class IOAVConnection: @unchecked Sendable {
    let dcpAVService: io_service_t
    let ioAVService: UnsafeMutableRawPointer

    init(dcpAVService: io_service_t, ioAVService: UnsafeMutableRawPointer) {
        self.dcpAVService = dcpAVService
        self.ioAVService = ioAVService
    }

    deinit {
        Unmanaged<AnyObject>.fromOpaque(ioAVService).release()
        IOObjectRelease(dcpAVService)
    }
}

/// Runtime binding keeps the app linkable when Apple's private IOAV symbols
/// change or disappear, allowing a useful error instead of a launch failure.
private final class IOAVFunctions {
    typealias CreateWithService =
        @convention(c) (
            UnsafeRawPointer?,
            io_service_t
        ) -> UnsafeMutableRawPointer?
    typealias ReadI2C =
        @convention(c) (
            UnsafeMutableRawPointer?,
            UInt32,
            UInt32,
            UnsafeMutableRawPointer?,
            UInt32
        ) -> IOReturn
    typealias WriteI2C =
        @convention(c) (
            UnsafeMutableRawPointer?,
            UInt32,
            UInt32,
            UnsafeRawPointer?,
            UInt32
        ) -> IOReturn

    let createWithService: CreateWithService
    let readI2C: ReadI2C
    let writeI2C: WriteI2C

    init() throws {
        createWithService = try Self.create.resolve()
        readI2C = try Self.read.resolve()
        writeI2C = try Self.write.resolve()
    }

    private static let create = PrivateSymbol<CreateWithService>(
        frameworkPath: PrivateFrameworks.ioKit, name: "IOAVServiceCreateWithService"
    )
    private static let read = PrivateSymbol<ReadI2C>(
        frameworkPath: PrivateFrameworks.ioKit, name: "IOAVServiceReadI2C"
    )
    private static let write = PrivateSymbol<WriteI2C>(
        frameworkPath: PrivateFrameworks.ioKit, name: "IOAVServiceWriteI2C"
    )
}
