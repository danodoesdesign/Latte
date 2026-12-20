import Foundation

/// Pure DDC/CI message encoding and decoding for monitor VCP features.
///
/// `IOAVServiceWriteI2C` receives the request bytes returned by this type with
/// `0x37` as the seven-bit display address and `0x51` as the data address.
/// Espresso's implementation calculates request checksums from the display
/// address, command, feature code, and value bytes. It deliberately excludes
/// both the I2C data address and the DDC/CI length byte.
public enum DDCProtocol {
    public static let displayI2CAddress: UInt32 = 0x37
    public static let hostDataAddress: UInt32 = 0x51

    private static let displayWriteAddress: UInt8 = 0x6E
    private static let hostReplyAddress: UInt8 = 0x50
    private static let displayReplyAddress: UInt8 = 0x6E
    private static let getVCPCommand: UInt8 = 0x01
    private static let getVCPReplyCommand: UInt8 = 0x02
    private static let setVCPCommand: UInt8 = 0x03

    /// Creates the bytes written after the `0x51` I2C data address for a Get
    /// VCP Feature request.
    public static func getVCPRequest(code: UInt8) -> [UInt8] {
        var request: [UInt8] = [0x82, getVCPCommand, code]
        request.append(requestChecksum(for: request))
        return request
    }

    /// Creates the bytes written after the `0x51` I2C data address for a Set
    /// VCP Feature request. Multi-byte values use the big-endian byte order
    /// required by DDC/CI.
    public static func setVCPRequest(code: UInt8, value: UInt16) -> [UInt8] {
        var request: [UInt8] = [
            0x84,
            setVCPCommand,
            code,
            UInt8(truncatingIfNeeded: value >> 8),
            UInt8(truncatingIfNeeded: value),
        ]
        request.append(requestChecksum(for: request))
        return request
    }

    /// Parses an 11-byte Get VCP Feature reply returned by the display.
    ///
    /// When supplied, `expectedCode` prevents a delayed reply for another VCP
    /// feature from being accepted as the response to the current request.
    public static func parseVCPReply(
        _ reply: [UInt8],
        expectedCode: UInt8? = nil
    ) throws -> DDCVCPValue {
        guard reply.count >= 2 else {
            throw DDCProtocolError.invalidReplyLength(expected: 11, actual: reply.count)
        }

        guard reply[0] == displayReplyAddress else {
            throw DDCProtocolError.invalidReplySource(reply[0])
        }

        let lengthByte = reply[1]
        guard lengthByte & 0x80 == 0x80 else {
            throw DDCProtocolError.invalidLengthByte(lengthByte)
        }

        let payloadLength = Int(lengthByte & 0x7F)
        let expectedLength = payloadLength + 3
        guard reply.count == expectedLength else {
            throw DDCProtocolError.invalidReplyLength(
                expected: expectedLength,
                actual: reply.count
            )
        }

        guard payloadLength == 8 else {
            throw DDCProtocolError.invalidPayloadLength(payloadLength)
        }

        let expectedChecksum = replyChecksum(for: Array(reply.dropLast()))
        let actualChecksum = reply[reply.count - 1]
        guard actualChecksum == expectedChecksum else {
            throw DDCProtocolError.invalidChecksum(
                expected: expectedChecksum,
                actual: actualChecksum
            )
        }

        guard reply[2] == getVCPReplyCommand else {
            throw DDCProtocolError.unexpectedCommand(reply[2])
        }

        guard reply[3] == 0 else {
            throw DDCProtocolError.vcpResult(reply[3])
        }

        let code = reply[4]
        if let expectedCode, code != expectedCode {
            throw DDCProtocolError.unexpectedVCPCode(
                expected: expectedCode,
                actual: code
            )
        }

        return DDCVCPValue(
            code: code,
            typeCode: reply[5],
            maximumValue: UInt16(reply[6]) << 8 | UInt16(reply[7]),
            currentValue: UInt16(reply[8]) << 8 | UInt16(reply[9])
        )
    }

    /// Maps Espresso's observed orientation VCP values to clockwise macOS
    /// display rotation values.
    public static func rotationDegrees(forOrientationValue value: UInt16) -> Int? {
        switch value {
        case 1: 0
        case 2: 90
        case 3: 180
        case 4: 270
        default: nil
        }
    }

    private static func requestChecksum(for request: [UInt8]) -> UInt8 {
        checksum(seed: displayWriteAddress, bytes: Array(request.dropFirst()))
    }

    private static func replyChecksum(for replyWithoutChecksum: [UInt8]) -> UInt8 {
        checksum(seed: hostReplyAddress, bytes: replyWithoutChecksum)
    }

    private static func checksum(seed: UInt8, bytes: [UInt8]) -> UInt8 {
        bytes.reduce(seed, ^)
    }
}

public struct DDCVCPValue: Sendable, Equatable {
    public let code: UInt8
    public let typeCode: UInt8
    public let maximumValue: UInt16
    public let currentValue: UInt16

    public init(
        code: UInt8,
        typeCode: UInt8,
        maximumValue: UInt16,
        currentValue: UInt16
    ) {
        self.code = code
        self.typeCode = typeCode
        self.maximumValue = maximumValue
        self.currentValue = currentValue
    }

    /// The Espresso sensor orientation represented by an orientation VCP
    /// response, or `nil` for another feature or an unknown sensor value.
    public var orientation: DisplayRotation? {
        guard
            code == VCPCode.orientation,
            let degrees = DDCProtocol.rotationDegrees(
                forOrientationValue: currentValue
            )
        else {
            return nil
        }
        return DisplayRotation(rawValue: degrees)
    }
}

public enum DDCProtocolError: LocalizedError, Sendable, Equatable {
    case invalidReplyLength(expected: Int, actual: Int)
    case invalidReplySource(UInt8)
    case invalidLengthByte(UInt8)
    case invalidPayloadLength(Int)
    case invalidChecksum(expected: UInt8, actual: UInt8)
    case unexpectedCommand(UInt8)
    case vcpResult(UInt8)
    case unexpectedVCPCode(expected: UInt8, actual: UInt8)

    public var errorDescription: String? {
        switch self {
        case let .invalidReplyLength(expected, actual):
            "The display's reply was \(actual) bytes instead of \(expected)."
        case let .invalidReplySource(source):
            "The display's reply came from an unexpected address (0x\(String(source, radix: 16))). It may have been busy."
        case let .invalidLengthByte(byte):
            "The display's reply had an invalid length byte (0x\(String(byte, radix: 16)))."
        case let .invalidPayloadLength(length):
            "The display's reply carried \(length) payload bytes, which is not a VCP reply."
        case let .invalidChecksum(expected, actual):
            "The display's reply was corrupted (checksum 0x\(String(actual, radix: 16)), expected 0x\(String(expected, radix: 16)))."
        case let .unexpectedCommand(command):
            "The display answered with command 0x\(String(command, radix: 16)) instead of a VCP reply."
        case let .vcpResult(code):
            "The display rejected the VCP request (result \(code))."
        case let .unexpectedVCPCode(expected, actual):
            "The display answered for VCP code 0x\(String(actual, radix: 16)) instead of 0x\(String(expected, radix: 16))."
        }
    }
}
