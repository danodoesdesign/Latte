import Testing

@testable import LatteCore

@Suite("DDC/CI protocol")
struct DDCProtocolTests {
    @Test("Get VCP requests match the observed Espresso packets")
    func getVCPRequests() {
        #expect(
            DDCProtocol.getVCPRequest(code: VCPCode.brightness)
                == [0x82, 0x01, 0x10, 0x7F]
        )
        #expect(
            DDCProtocol.getVCPRequest(code: VCPCode.orientation)
                == [0x82, 0x01, 0xAA, 0xC5]
        )
    }

    @Test("Set VCP requests encode a big-endian value and checksum")
    func setVCPRequest() {
        #expect(
            DDCProtocol.setVCPRequest(code: 0x10, value: 0x1234)
                == [0x84, 0x03, 0x10, 0x12, 0x34, 0x5B]
        )
    }

    @Test("A brightness VCP reply is parsed")
    func parseBrightnessReply() throws {
        let reply: [UInt8] = [
            0x6E, 0x88, 0x02, 0x00, 0x10, 0x00,
            0x00, 0x64, 0x00, 0x1F, 0xDF,
        ]

        let value = try DDCProtocol.parseVCPReply(reply, expectedCode: 0x10)

        #expect(value.code == 0x10)
        #expect(value.typeCode == 0)
        #expect(value.maximumValue == 100)
        #expect(value.currentValue == 31)
    }

    @Test("An orientation VCP reply is parsed")
    func parseOrientationReply() throws {
        let reply: [UInt8] = [
            0x6E, 0x88, 0x02, 0x00, 0xAA, 0x00,
            0x00, 0x04, 0x00, 0x01, 0x1B,
        ]

        let value = try DDCProtocol.parseVCPReply(reply, expectedCode: 0xAA)

        #expect(value.code == 0xAA)
        #expect(value.maximumValue == 4)
        #expect(value.currentValue == 1)
        #expect(value.orientation == .landscape)
        #expect(
            DDCProtocol.rotationDegrees(forOrientationValue: value.currentValue) == 0
        )
    }

    @Test("A reply with a bad checksum is rejected")
    func invalidChecksum() {
        let reply: [UInt8] = [
            0x6E, 0x88, 0x02, 0x00, 0x10, 0x00,
            0x00, 0x64, 0x00, 0x1F, 0x00,
        ]

        #expect(throws: DDCProtocolError.invalidChecksum(expected: 0xDF, actual: 0x00)) {
            try DDCProtocol.parseVCPReply(reply, expectedCode: 0x10)
        }
    }

    @Test("A truncated reply is rejected")
    func truncatedReply() {
        let reply: [UInt8] = [
            0x6E, 0x88, 0x02, 0x00, 0x10, 0x00,
            0x00, 0x64, 0x00, 0x1F,
        ]

        #expect(throws: DDCProtocolError.invalidReplyLength(expected: 11, actual: 10)) {
            try DDCProtocol.parseVCPReply(reply, expectedCode: 0x10)
        }
    }

    @Test("A reply for a different VCP feature is rejected")
    func unexpectedVCPCode() {
        let reply: [UInt8] = [
            0x6E, 0x88, 0x02, 0x00, 0xAA, 0x00,
            0x00, 0x04, 0x00, 0x01, 0x1B,
        ]

        #expect(throws: DDCProtocolError.unexpectedVCPCode(expected: 0x10, actual: 0xAA)) {
            try DDCProtocol.parseVCPReply(reply, expectedCode: 0x10)
        }
    }

    @Test(
        "Orientation values map to rotations",
        arguments: [
            OrientationFixture(value: 1, degrees: 0),
            OrientationFixture(value: 2, degrees: 90),
            OrientationFixture(value: 3, degrees: 180),
            OrientationFixture(value: 4, degrees: 270),
        ]
    )
    func orientationMapping(fixture: OrientationFixture) {
        #expect(
            DDCProtocol.rotationDegrees(forOrientationValue: fixture.value)
                == fixture.degrees
        )
    }

    @Test("Unknown orientation values and unsupported angles are rejected")
    func unknownOrientation() {
        #expect(DDCProtocol.rotationDegrees(forOrientationValue: 0) == nil)
        #expect(DDCProtocol.rotationDegrees(forOrientationValue: 5) == nil)
        #expect(
            DDCVCPValue(
                code: VCPCode.orientation,
                typeCode: 0,
                maximumValue: 4,
                currentValue: 5
            ).orientation == nil
        )
        #expect(
            DDCVCPValue(
                code: VCPCode.brightness,
                typeCode: 0,
                maximumValue: 100,
                currentValue: 1
            ).orientation == nil
        )
    }
}

struct OrientationFixture: Sendable {
    let value: UInt16
    let degrees: Int
}
