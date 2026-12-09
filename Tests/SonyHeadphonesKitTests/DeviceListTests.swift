@testable import SonyHeadphonesKit
import Testing

@Suite("Multipoint device list and playback switching (second message table)")
struct DeviceListTests {
    /// One entry of the list: the MAC as 17 ASCII characters, the connection status, a
    /// 3-byte Bluetooth class of device (only with inquired type 0x02, and skipped by the
    /// decoder), the name length and the UTF-8 name.
    func entry(mac: String, status: UInt8, name: String, classOfDevice: [UInt8]? = [0x5a, 0x02, 0x0c]) -> [UInt8] {
        entry(mac: mac, status: status, nameBytes: Array(name.utf8), classOfDevice: classOfDevice)
    }

    func entry(mac: String, status: UInt8, nameBytes: [UInt8], classOfDevice: [UInt8]? = [0x5a, 0x02, 0x0c]) -> [UInt8] {
        var out = Array(mac.utf8) + [status]
        if let classOfDevice { out += classOfDevice }
        return out + [UInt8(nameBytes.count)] + nameBytes
    }

    @Test("Two connected devices, the first one playing")
    func decodesTwoDevices() {
        let payload = bytes("37 02 02")
            + entry(mac: "AA:BB:CC:DD:EE:01", status: 0x01, name: "MacBook Pro")
            + entry(mac: "AA:BB:CC:DD:EE:02", status: 0x02, name: "iPhone")
            + [0x01] // playback status: the device whose status is 0x01 is playing
        #expect(SonyCommands.decodeDeviceList(payload) == [
            MultipointDevice(macAddress: "AA:BB:CC:DD:EE:01", name: "MacBook Pro", connectedStatus: 0x01, isPlayback: true),
            MultipointDevice(macAddress: "AA:BB:CC:DD:EE:02", name: "iPhone", connectedStatus: 0x02, isPlayback: false),
        ])
    }

    @Test("A paired but disconnected device is never the playback source")
    func disconnectedDeviceIsNotPlaying() {
        let payload = bytes("39 02 01") + entry(mac: "AA:BB:CC:DD:EE:03", status: 0x00, name: "iPad") + [0x00]
        let devices = SonyCommands.decodeDeviceList(payload)
        #expect(devices == [
            MultipointDevice(macAddress: "AA:BB:CC:DD:EE:03", name: "iPad", connectedStatus: 0x00, isPlayback: false),
        ])
        #expect(devices?.first?.isConnected == false)
    }

    @Test("Inquired type 0x00 has no class-of-device bytes")
    func decodesWithoutClassOfDevice() {
        let payload = bytes("37 00 01")
            + entry(mac: "AA:BB:CC:DD:EE:04", status: 0x01, name: "Pixel", classOfDevice: nil)
            + [0x01]
        #expect(SonyCommands.decodeDeviceList(payload) == [
            MultipointDevice(macAddress: "AA:BB:CC:DD:EE:04", name: "Pixel", connectedStatus: 0x01, isPlayback: true),
        ])
    }

    @Test("A name that isn't valid UTF-8 shows as \"Unknown device\"")
    func invalidNameFallsBack() {
        let payload = bytes("37 02 01") + entry(mac: "AA:BB:CC:DD:EE:05", status: 0x01, nameBytes: [0xff, 0xfe]) + [0x01]
        #expect(SonyCommands.decodeDeviceList(payload)?.first?.name == MultipointDevice.unknownName)
    }

    @Test("An empty list decodes to no devices")
    func emptyList() {
        #expect(SonyCommands.decodeDeviceList(bytes("37 02 00 00")) == [])
    }

    @Test("A list cut short is rejected rather than half read")
    func truncatedListIsRejected() {
        let payload = bytes("37 02 01") + entry(mac: "AA:BB:CC:DD:EE:01", status: 0x01, name: "MacBook Pro") + [0x01]
        #expect(SonyCommands.decodeDeviceList(Array(payload.dropLast(5))) == nil)
    }

    @Test("A reply with another inquired type is rejected")
    func rejectsOtherType() {
        #expect(SonyCommands.decodeDeviceList(bytes("37 01 00 00")) == nil)
    }

    @Test("The list becomes an event only on the second message table")
    func onlyOnSecondTable() {
        let payload = bytes("37 02 01") + entry(mac: "AA:BB:CC:DD:EE:01", status: 0x01, name: "Mac") + [0x01]
        let device = MultipointDevice(macAddress: "AA:BB:CC:DD:EE:01", name: "Mac", connectedStatus: 0x01, isPlayback: true)
        #expect(SonyEventDecoder.decode(payload: payload, messageType: .command2) == .deviceList([device]))
        #expect(SonyEventDecoder.decode(payload: payload, messageType: .command1) == nil)
    }

    @Test("Switching the playback source sends the MAC address as text")
    func buildsCommands() {
        #expect(SonyCommands.buildDeviceListGet() == bytes("36 02"))
        #expect(SonyCommands.buildSourceSwitchSet(macAddress: "AA:BB:CC:DD:EE:FF")
            == bytes("3c 01") + Array("AA:BB:CC:DD:EE:FF".utf8))
        #expect(SonyCommands.buildSourceSwitchSet(macAddress: "AA:BB:CC") == nil)
    }
}

@Suite("Recognizing the headphones among paired devices")
struct HeadphonesRecognitionTests {
    @Test("The headphones are recognized by name, also when the person renamed them", arguments: [
        "WH-1000XM6", "Simone’s WH-1000XM6", "wh-1000xm6",
    ])
    func recognizes(name: String) {
        #expect(RFCOMMConnection.isLikelyXM6(PairedDeviceInfo(id: "AA:BB:CC:DD:EE:FF", name: name)))
    }

    @Test("Other headphones and devices are not", arguments: [
        "WH-1000XM5", "AirPods Pro", "MacBook Pro",
    ])
    func ignoresOthers(name: String) {
        #expect(!RFCOMMConnection.isLikelyXM6(PairedDeviceInfo(id: "AA:BB:CC:DD:EE:FF", name: name)))
    }
}
