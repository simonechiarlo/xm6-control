import Testing
@testable import SonyHeadphonesKit

@Suite("SonyMessage: framing, escaping and checksum")
struct SonyMessageTests {
    @Test("The init command encodes byte for byte")
    func encodesInit() {
        let message = SonyMessage(type: .command1, sequenceNumber: 0, payload: SonyCommands.buildInit())
        // Header, type 0x0c, sequence 0, length 2, payload 00 00, checksum 0x0e, trailer.
        #expect(message.encode() == bytes("3e 0c 00 00 00 00 02 00 00 0e 3c"))
    }

    @Test("An ACK carries only its sequence number")
    func encodesAck() {
        let ack = SonyMessage(type: .ack, sequenceNumber: 1, payload: [])
        #expect(ack.encode() == bytes("3e 01 01 00 00 00 00 02 3c"))
    }

    @Test("Header, trailer and escape bytes inside a frame are escaped")
    func escapesReservedPayloadBytes() {
        let message = SonyMessage(type: .command1, sequenceNumber: 1, payload: bytes("3e 3c 3d 41"))
        // Each becomes 0x3d followed by the byte with bit 4 cleared:
        // 3e -> 3d 2e, 3c -> 3d 2c, 3d -> 3d 2d. 0x41 is left alone.
        #expect(message.encode() == bytes("3e 0c 01 00 00 00 04 3d 2e 3d 2c 3d 2d 41 09 3c"))
    }

    @Test("A checksum equal to a reserved byte is escaped too")
    func escapesChecksum() {
        // 0x0c (type) + 0x01 (length) + 0x2f = 0x3c, the trailer value.
        let message = SonyMessage(type: .command1, sequenceNumber: 0, payload: [0x2f])
        #expect(message.encode() == bytes("3e 0c 00 00 00 00 01 2f 3d 2c 3c"))
        #expect(SonyMessage.decode(rawFrame: message.encode()) == message)
    }

    @Test("The checksum is the sum of the bytes, modulo 256")
    func checksumWrapsAround() {
        #expect(SonyMessage.checksum([]) == 0x00)
        #expect(SonyMessage.checksum(bytes("0c 00 00 00 00 02 00 00")) == 0x0e)
        #expect(SonyMessage.checksum(bytes("ff 01")) == 0x00)
        #expect(SonyMessage.checksum(bytes("80 80 05")) == 0x05)
    }

    @Test("Unescaping undoes escaping for every byte value")
    func escapeRoundTrip() {
        let everyByte = (0...255).map { UInt8($0) }
        let escaped = SonyMessage.escape(everyByte)
        // No literal delimiter survives escaping, which is what lets FrameParser split frames.
        #expect(!escaped.contains(SonyMessage.header))
        #expect(!escaped.contains(SonyMessage.trailer))
        #expect(SonyMessage.unescape(escaped) == everyByte)
    }

    @Test("Decoding an encoded message gives back the same message", arguments: [
        SonyMessage(type: .command1, sequenceNumber: 0, payload: [0x00, 0x00]),
        SonyMessage(type: .command2, sequenceNumber: 1, payload: [0x36, 0x02]),
        SonyMessage(type: .ack, sequenceNumber: 0, payload: []),
        SonyMessage(type: .command1, sequenceNumber: 1, payload: (0...255).map { UInt8($0) }),
    ])
    func roundTrip(message: SonyMessage) {
        #expect(SonyMessage.decode(rawFrame: message.encode()) == message)
    }

    @Test("A frame with a wrong checksum is rejected")
    func rejectsWrongChecksum() {
        var frame = SonyMessage(type: .command1, sequenceNumber: 0, payload: bytes("22 00")).encode()
        #expect(frame == bytes("3e 0c 00 00 00 00 02 22 00 30 3c"))
        frame[frame.count - 2] = 0x31
        #expect(SonyMessage.decode(rawFrame: frame) == nil)
    }

    @Test("A frame whose length field disagrees with its payload is rejected")
    func rejectsLengthMismatch() {
        // Claims three payload bytes but carries two. The checksum is right for these bytes.
        #expect(SonyMessage.decode(rawFrame: bytes("3e 0c 00 00 00 00 03 22 00 31 3c")) == nil)
    }

    @Test("A frame with an unknown message type is rejected")
    func rejectsUnknownType() {
        #expect(SonyMessage.decode(rawFrame: bytes("3e 05 00 00 00 00 00 05 3c")) == nil)
    }

    @Test("Truncated or unframed bytes are rejected", arguments: [
        "",
        "3e",
        "3e 3c",
        "3e 0c 00 00 3c",             // shorter than the 9-byte minimum
        "0c 00 00 00 00 00 0c 3c",    // no header
        "3e 0c 00 00 00 00 00 0c",    // no trailer
    ])
    func rejectsMalformed(hex: String) {
        #expect(SonyMessage.decode(rawFrame: bytes(hex)) == nil)
    }
}
