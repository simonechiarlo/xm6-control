@testable import SonyHeadphonesKit
import Testing

@Suite("FrameParser: reassembling frames from Bluetooth reads")
struct FrameParserTests {
    /// Two ordinary frames to feed the parser: a battery report and an ACK.
    let battery = SonyMessage(type: .command1, sequenceNumber: 1, payload: bytes("25 00 48 00"))
    let ack = SonyMessage(type: .ack, sequenceNumber: 0, payload: [])

    /// The ceiling on an incomplete frame (FrameParser.maxBufferedBytes): 8 KB.
    let cap = 8192

    @Test("A complete frame in one read gives one message")
    func oneFrame() {
        let parser = FrameParser()
        #expect(parser.feed(battery.encode()) == [battery])
    }

    @Test("A frame arriving one byte at a time is delivered when its trailer arrives")
    func byteByByte() {
        let parser = FrameParser()
        let frame = battery.encode()
        for byte in frame.dropLast() {
            #expect(parser.feed([byte]).isEmpty)
        }
        #expect(parser.feed([SonyMessage.trailer]) == [battery])
    }

    @Test("A frame split across two reads is put back together")
    func splitAcrossReads() {
        let parser = FrameParser()
        let frame = battery.encode()
        #expect(parser.feed(Array(frame.prefix(4))).isEmpty)
        #expect(parser.feed(Array(frame.dropFirst(4)) + ack.encode()) == [battery, ack])
    }

    @Test("Several frames in one read are all delivered, in order")
    func severalFramesInOneRead() {
        let parser = FrameParser()
        #expect(parser.feed(ack.encode() + battery.encode() + ack.encode()) == [ack, battery, ack])
    }

    @Test("Bytes before a header are skipped")
    func skipsNoiseBeforeHeader() {
        let parser = FrameParser()
        #expect(parser.feed(bytes("00 ff 12") + battery.encode()) == [battery])
    }

    @Test("A corrupt frame is dropped without losing the frame after it")
    func dropsCorruptFrame() {
        var corrupt = battery.encode()
        corrupt[corrupt.count - 2] &+= 1 // break the checksum
        let parser = FrameParser()
        #expect(parser.feed(corrupt + ack.encode()) == [ack])
    }

    @Test("An escaped trailer value inside a payload doesn't end the frame early")
    func escapedTrailerInPayload() throws {
        // Source switch payloads start with 0x3c, the same value as the trailer.
        let payload = try #require(SonyCommands.buildSourceSwitchSet(macAddress: "AA:BB:CC:DD:EE:FF"))
        let message = SonyMessage(type: .command2, sequenceNumber: 0, payload: payload)
        let parser = FrameParser()
        #expect(parser.feed(message.encode()) == [message])
    }

    @Test("reset() throws away a half-received frame")
    func resetDiscardsPartialFrame() {
        let parser = FrameParser()
        let frame = battery.encode()
        #expect(parser.feed(Array(frame.prefix(5))).isEmpty)
        parser.reset()
        #expect(parser.feed(Array(frame.dropFirst(5))).isEmpty)
        #expect(parser.feed(ack.encode()) == [ack])
    }

    @Test("An incomplete frame of up to 8 KB is kept for the next read")
    func keepsIncompleteFrameUpToCap() {
        let large = SonyMessage(type: .command1, sequenceNumber: 0, payload: [UInt8](repeating: 0, count: cap + 100))
        let frame = large.encode()
        let parser = FrameParser()
        #expect(parser.feed(Array(frame.prefix(cap))).isEmpty)
        #expect(parser.feed(Array(frame.dropFirst(cap))) == [large])
    }

    @Test("An incomplete frame that grows past 8 KB is dropped, and parsing carries on")
    func dropsIncompleteFrameOverCap() {
        let large = SonyMessage(type: .command1, sequenceNumber: 0, payload: [UInt8](repeating: 0, count: cap + 100))
        let frame = large.encode()
        let parser = FrameParser()
        #expect(parser.feed(Array(frame.prefix(cap + 1))).isEmpty)
        // The rest of the dropped frame has no header of its own, so it's ignored too...
        #expect(parser.feed(Array(frame.dropFirst(cap + 1))).isEmpty)
        // ...and the next frame is read normally.
        #expect(parser.feed(battery.encode()) == [battery])
    }
}
