//
//  MalformedInputTests.swift
//

import XCTest
@testable import AirTouch2Plus

final class MalformedInputTests: XCTestCase {

    // MARK: - CRC Validation

    func testPacketWithCorrectCRC() throws {
        let packet = Packet(
            address: .init(bytes: [0x80, 0xb0]),
            messageID: 0x01,
            messageType: 0xc0,
            data: [0x21, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
        )

        let decoded = Packet(bytes: packet.bytes)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded, packet)
    }

    func testPacketWithIncorrectCRC() throws {
        var bytes: [UInt8] = [
            0x55, 0x55,
            0x80, 0xb0, 0x01, 0xc0, 0x00, 0x08,
            0x21, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
            0xa4, 0x31
        ]

        // Corrupt the CRC
        bytes[bytes.count - 1] = 0x00

        XCTAssertNil(Packet(bytes: bytes))
    }

    func testPacketWithCorruptedData() throws {
        var bytes: [UInt8] = [
            0x55, 0x55,
            0x80, 0xb0, 0x01, 0xc0, 0x00, 0x08,
            0x21, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
            0xa4, 0x31
        ]

        // Corrupt a data byte (CRC no longer matches)
        bytes[8] = 0xFF

        XCTAssertNil(Packet(bytes: bytes))
    }

    // MARK: - Truncated Packets

    func testPacketTruncatedBeforeData() throws {
        // Header only, no data or CRC
        let bytes: [UInt8] = [
            0x55, 0x55,
            0x80, 0xb0, 0x01, 0xc0, 0x00, 0x08
        ]

        XCTAssertNil(Packet(bytes: bytes))
    }

    func testPacketTruncatedData() throws {
        // Header says length=8 but only 4 data bytes present
        let bytes: [UInt8] = [
            0x55, 0x55,
            0x80, 0xb0, 0x01, 0xc0, 0x00, 0x08,
            0x21, 0x00, 0x00, 0x00
        ]

        XCTAssertNil(Packet(bytes: bytes))
    }

    func testPacketMissingCRC() throws {
        // Header + full data but no CRC bytes
        let bytes: [UInt8] = [
            0x55, 0x55,
            0x80, 0xb0, 0x01, 0xc0, 0x00, 0x08,
            0x21, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
        ]

        XCTAssertNil(Packet(bytes: bytes))
    }

    func testPacketTooShortForHeader() throws {
        let bytes: [UInt8] = [0x55, 0x55, 0x80]
        XCTAssertNil(Packet(bytes: bytes))
    }

    func testEmptyBytes() throws {
        XCTAssertNil(Packet(bytes: []))
    }

    // MARK: - RepeatingData Bounds

    func testRepeatingDataNormalBytesAtBoundary() throws {
        // normalBytesLength=2, repeatsCount=0, repeatsLength=0, normalBytes=[0xAA, 0xBB]
        let bytes: [UInt8] = [
            0x00, 0x02, // normalBytesLength = 2
            0x00, 0x00, // repeatsCount = 0
            0x00, 0x00, // repeatsLength = 0
            0xAA, 0xBB  // normalBytes (exactly at boundary)
        ]

        let result = Packet.RepeatingData(
            type: GroupStatusMessage.Group.self,
            bytes: bytes
        )

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.normalBytes, [0xAA, 0xBB])
    }

    func testRepeatingDataNormalBytesPastBoundary() throws {
        // Claims 4 normal bytes but only 2 available
        let bytes: [UInt8] = [
            0x00, 0x04, // normalBytesLength = 4
            0x00, 0x00, // repeatsCount = 0
            0x00, 0x00, // repeatsLength = 0
            0xAA, 0xBB  // only 2 bytes available
        ]

        let result = Packet.RepeatingData(
            type: GroupStatusMessage.Group.self,
            bytes: bytes
        )

        XCTAssertNil(result)
    }

    func testRepeatingDataTruncatedRepeats() throws {
        // Claims 2 repeats of 8 bytes each, but only provides 1
        let bytes: [UInt8] = [
            0x00, 0x00, // normalBytesLength = 0
            0x00, 0x02, // repeatsCount = 2
            0x00, 0x08, // repeatsLength = 8
            // Only 8 bytes (1 repeat) instead of 16 (2 repeats)
            0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, 0x00
        ]

        let result = Packet.RepeatingData(
            type: GroupStatusMessage.Group.self,
            bytes: bytes
        )

        XCTAssertNotNil(result)
        // Should parse the one valid repeat and stop
        XCTAssertEqual(result?.repeats.count, 1)
    }

    func testRepeatingDataZeroRepeats() throws {
        let bytes: [UInt8] = [
            0x00, 0x00, // normalBytesLength = 0
            0x00, 0x00, // repeatsCount = 0
            0x00, 0x08, // repeatsLength = 8
        ]

        let result = Packet.RepeatingData(
            type: GroupStatusMessage.Group.self,
            bytes: bytes
        )

        XCTAssertNotNil(result)
        XCTAssertEqual(result?.repeats.count, 0)
    }

    // MARK: - Truncated Message Parsing

    func testGroupNameResponseTruncatedLastGroup() throws {
        // Valid command + one full group (9 bytes) + partial second group
        let commandBytes: [UInt8] = [0xff, 0x12]
        let fullGroup: [UInt8] = [0x00, 0x47, 0x72, 0x6f, 0x75, 0x70, 0x31, 0x00, 0x00]
        let partialGroup: [UInt8] = [0x01, 0x4b, 0x69] // only 3 of 9 bytes

        let bytes = commandBytes + fullGroup + partialGroup

        // Should parse the first group and stop without crashing
        let result = GroupNameResponseMessage(bytes: bytes)

        // The modular guard (bytes.count - 2) % 9 != 0 rejects this
        XCTAssertNil(result)
    }

    func testGroupNameResponseValidSingleGroup() throws {
        let bytes: [UInt8] = [
            0xff, 0x12,
            0x00, 0x47, 0x72, 0x6f, 0x75, 0x70, 0x31, 0x00, 0x00
        ]

        let result = GroupNameResponseMessage(bytes: bytes)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.groups.count, 1)
        XCTAssertEqual(result?.groups.first?.groupID, 0)
        XCTAssertEqual(result?.groups.first?.name, "Group1")
    }

    func testUnitAbilitiesResponseTruncatedLastUnit() throws {
        // Valid command + partial unit data (less than 24 bytes)
        let commandBytes: [UInt8] = [0xff, 0x11]
        let partialUnit: [UInt8] = [0x00, 0x16, 0x55, 0x4e, 0x49, 0x54] // only 6 of 24 bytes

        let bytes = commandBytes + partialUnit

        // The modular guard (bytes.count - 2) % 24 != 0 rejects this
        let result = UnitAbilitiesResponseMessage(bytes: bytes)
        XCTAssertNil(result)
    }

    func testUnitAbilitiesResponseValidSingleUnit() throws {
        let bytes: [UInt8] = [
            0xff, 0x11, 0x00, 0x16,
            0x55, 0x4e, 0x49, 0x54, 0x00, 0x00, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
            0x00, 0x04, 0x1b, 0x1d, 0x11, 0x1f
        ]

        let result = UnitAbilitiesResponseMessage(bytes: bytes)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.units.count, 1)
        XCTAssertEqual(result?.units.first?.unitName, "UNIT")
    }

    // MARK: - Temperature Clamping

    func testTemperatureClampingInUnitAbilities() throws {
        let unit = UnitAbilitiesResponseMessage.Unit(
            unitID: 0,
            unitName: "TEST",
            startGroupNumber: 0,
            numGroups: 1,
            supportedModes: [.cool],
            supportedFanSpeeds: [.auto],
            minSetPoint: .init(0),
            maxSetPoint: .init(255)
        )

        let bytes = unit.bytes

        // Verify min/max encode without crashing
        XCTAssertEqual(bytes[bytes.count - 2], 0)
        XCTAssertEqual(bytes[bytes.count - 1], 255)

        // Round-trip
        let decoded = UnitAbilitiesResponseMessage.Unit(bytes: bytes)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.minSetPoint.value, 0)
        XCTAssertEqual(decoded?.maxSetPoint.value, 255)
    }

    func testTemperatureClampingOutOfRange() throws {
        let unit = UnitAbilitiesResponseMessage.Unit(
            unitID: 0,
            unitName: "TEST",
            startGroupNumber: 0,
            numGroups: 1,
            supportedModes: [.cool],
            supportedFanSpeeds: [.auto],
            minSetPoint: .init(-5),
            maxSetPoint: .init(300)
        )

        // Should not crash — values get clamped
        let bytes = unit.bytes
        XCTAssertEqual(bytes[bytes.count - 2], 0)   // -5 clamped to 0
        XCTAssertEqual(bytes[bytes.count - 1], 255)  // 300 clamped to 255
    }
}
