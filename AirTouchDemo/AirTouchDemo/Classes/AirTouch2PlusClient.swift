//
//  AirTouch2PlusClient.swift
//

import Foundation
import Network
import AirTouch2Plus

public class AirTouch2PlusClient {
    public var connection: AirTouch2PlusConnection?

    public var stateUpdateHandler: AirTouch2PlusConnection.StateUpdateHandler?
    public var packetReceivedHandler: AirTouch2PlusConnection.PacketReceivedHandler?

    public init() {

    }

    public func connect(endpoint: NWEndpoint) {
        self.connection?.disconnect()

        let connection = AirTouch2PlusConnection(stateUpdateHandler: stateUpdateHandler, packetReceivedHandler: packetReceivedHandler)
        connection.connect(endpoint: endpoint)
        self.connection = connection
    }

    public func disconnect() {
        self.connection?.disconnect()
        self.connection = nil
    }
}

