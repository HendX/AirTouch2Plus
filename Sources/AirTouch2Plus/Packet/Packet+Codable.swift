//
//  Packet+Codable.swift
//  

import Foundation

extension Packet: ByteEncodable {
    public var bytes: [UInt8] {
        header.bytes + data + crc16.bytes
    }
}

extension Packet: ByteDecodable {
    public init?(bytes: [UInt8]) {

        var idx: Int = 0

        var maxIdx = idx + MemoryLayout<Header>.size

        guard bytes.count >= maxIdx else {
            return nil
        }

        let headerBytes = Array(bytes[idx ..< maxIdx])

        guard let header = Header(bytes: headerBytes) else {
            return nil
        }

        self.header = header

        idx = maxIdx

        let dataLength = header.body.length
        maxIdx = idx + Int(dataLength)

        guard maxIdx <= bytes.count else {
            return nil
        }

        guard maxIdx > idx else {
            return nil
        }

        self.data = Array(bytes[idx ..< maxIdx])
        idx = maxIdx

        guard idx + 2 <= bytes.count else {
            return nil
        }

        let crc16Bytes: [UInt8] = [
            bytes[idx],
            bytes[idx + 1]
        ]
        idx += 2

        let crc16 = crc16Bytes.int16
        let expectedCrc16 = (header.body.bytes + data).crc16Modbus

        guard crc16 == expectedCrc16 else {
            return nil
        }

        self.crc16 = crc16
    }
}
