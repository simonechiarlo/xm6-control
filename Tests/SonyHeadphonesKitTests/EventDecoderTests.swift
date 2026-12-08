import Testing
@testable import SonyHeadphonesKit

@Suite("SonyEventDecoder: routing each payload to the right decoder")
struct EventDecoderTests {
    @Test("Each reply family becomes its own event")
    func routesEachFamily() {
        #expect(event("01 00 00 00 00 00 00 00") == .protocolInfo(.v2))
        #expect(event("25 00 1e 00") == .battery(BatteryStatus(level: 30, isCharging: false)))
        #expect(event("29 05 10 00") == .automaticPowerOff(.whenTakenOff))
        #expect(event("fd 0c 00 01") == .speakToChatConfig(SpeakToChatConfigState(sensitivity: .auto, timeout: .standard)))
        #expect(event("59 04 a0 0a 0b 0a 09 07 06 06 06 06 06 06")
            == .equalizer(EqualizerState(presetCode: 0xa0, bands: [5, 4, 3, 1, 0, 0, 0, 0, 0, 0], subtype: 0x04)))
        #expect(event("e7 09 00 01") == .bgmMode(enabled: true, roomSize: .middle))
        #expect(event("e9 03 01 02") == .bgmMode(enabled: false, roomSize: .large))
        #expect(event("e9 04 00") == .upmixCinema(true))
        #expect(event("e7 04 01") == .upmixCinema(false))
    }

    @Test("Opcodes shared by several settings go to the one whose layout matches")
    func sharedOpcodes() {
        // 0xf7 carries both pause-when-taken-off (3 bytes) and Speak-to-Chat (4 bytes).
        #expect(event("f7 01 00") == .pauseWhenTakenOff(true))
        #expect(event("f7 0c 00 01") == .speakToChatEnabled(true))
        // 0x29 carries both automatic power off (4 bytes) and pause-when-taken-off (3 bytes).
        #expect(event("29 05 11 00") == .automaticPowerOff(.off))
        #expect(event("29 01 01") == .pauseWhenTakenOff(false))
    }

    @Test("A shared opcode with a subtype that belongs to no known setting produces no event", arguments: [
        "29 01 10 00", // 0x29 with subtype 0x01 is not automatic power off
        "f7 0c 00",    // a Speak-to-Chat reply one byte short is not pause-when-taken-off
        "f7 01 00 01", // a pause-when-taken-off subtype with four bytes is not Speak-to-Chat
        "fb 01 00 01", // Speak-to-Chat settings carry subtype 0x0c
        "e7 05 00 01", // neither Background Music (0x09, 0x03) nor Cinema (0x04)
        "e7 05 00",
    ])
    func checksSubtypes(hex: String) {
        #expect(event(hex) == nil)
    }

    @Test("Payloads only reach the decoders of their own message table")
    func keepsTablesApart() {
        // A battery report on the second table, and a device list on the first.
        #expect(event("25 00 48 00", on: .command2) == nil)
        #expect(event("37 02 00 00", on: .command1) == nil)
    }

    @Test("Empty, unknown and malformed payloads produce no event", arguments: [
        "",            // nothing at all
        "99 00",       // unknown opcode
        "23 00",       // battery reply too short
        "f7 01",       // pause-when-taken-off reply too short
        "e7 09 00 07", // room size 0x07 doesn't exist
    ])
    func ignoresUnknownPayloads(hex: String) {
        #expect(event(hex) == nil)
    }
}
