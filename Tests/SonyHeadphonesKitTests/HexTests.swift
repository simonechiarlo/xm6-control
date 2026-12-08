@testable import SonyHeadphonesKit
import Testing

@Suite("Hex: bytes as text, for the protocol log and the probes")
struct HexTests {
    @Test("Bytes print as lowercase pairs separated by spaces")
    func formats() {
        #expect(Hex.string([0x58, 0x04, 0xa0]) == "58 04 a0")
        #expect(Hex.string([]) == "")
    }

    @Test("Hex text parses back to the same bytes, in either case")
    func parses() {
        #expect(Hex.bytes("58 04 a0") == [0x58, 0x04, 0xa0])
        #expect(Hex.bytes("58  04 A0") == [0x58, 0x04, 0xa0])
        #expect(Hex.bytes(Hex.string([0x00, 0x3c, 0xff])) == [0x00, 0x3c, 0xff])
    }

    @Test("Text that isn't all hex bytes is rejected, so a typo can't send another payload", arguments: [
        "", " ", "zz", "f6 zz 05", "100", "0x58", "58,04",
    ])
    func rejects(text: String) {
        #expect(Hex.bytes(text) == nil)
    }

    @Test("Probe payloads go on the first table, or on the second with a t2: prefix")
    func probePayloads() throws {
        let first = try #require(Hex.payload("f6 05"))
        #expect(first.type == .command1)
        #expect(first.bytes == [0xf6, 0x05])
        let second = try #require(Hex.payload("t2:36 02"))
        #expect(second.type == .command2)
        #expect(second.bytes == [0x36, 0x02])
        #expect(Hex.payload("t2:") == nil)
        #expect(Hex.payload("t3:36 02") == nil)
    }
}
