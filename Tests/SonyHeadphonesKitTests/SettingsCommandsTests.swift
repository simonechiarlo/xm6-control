@testable import SonyHeadphonesKit
import Testing

@Suite("Handshake, battery and the other settings")
struct SettingsCommandsTests {
    // MARK: Handshake

    @Test("The length of the init reply tells protocol v1 from v2")
    func protocolVersion() {
        #expect(SonyCommands.buildInit() == bytes("00 00"))
        #expect(SonyCommands.protocolVersion(fromInitReplyPayload: bytes("01 00 00 00")) == .v1)
        #expect(SonyCommands.protocolVersion(fromInitReplyPayload: bytes("01 00 00 00 00 00 00 00")) == .v2)
        #expect(SonyCommands.protocolVersion(fromInitReplyPayload: bytes("01 00 00")) == .unknown)
        #expect(SonyCommands.protocolVersion(fromInitReplyPayload: bytes("02 00 00 00")) == .unknown)
    }

    // MARK: Battery

    @Test("Battery level and charging state")
    func battery() {
        #expect(SonyCommands.buildBatteryGet() == bytes("22 00"))
        #expect(SonyCommands.decodeBattery(bytes("23 00 48 00")) == BatteryStatus(level: 72, isCharging: false))
        #expect(SonyCommands.decodeBattery(bytes("25 00 64 01")) == BatteryStatus(level: 100, isCharging: true))
    }

    @Test("A battery level outside 0-100 is clamped")
    func batteryLevelIsClamped() {
        #expect(SonyCommands.decodeBattery(bytes("23 00 c8 00"))?.level == 100) // 200%
        #expect(SonyCommands.decodeBattery(bytes("23 00 ff 00"))?.level == 100)
        #expect(BatteryStatus(level: -5, isCharging: false).level == 0)
    }

    @Test("Battery replies of another battery type, or too short, are rejected", arguments: [
        "23 01 48 00", // type 0x01, not the single battery (0x00) these headphones have
        "23 00 48",
    ])
    func batteryRejects(hex: String) {
        #expect(SonyCommands.decodeBattery(bytes(hex)) == nil)
    }

    // MARK: Automatic power off

    @Test("Automatic power off writes the two values the XM6 accepts")
    func automaticPowerOffWrites() {
        // Probed on a live XM6: [0x28, 0x05, element, 0x00] is accepted for 0x10 and 0x11.
        #expect(SonyCommands.buildAutomaticPowerOffSet(.whenTakenOff) == bytes("28 05 10 00"))
        #expect(SonyCommands.buildAutomaticPowerOffSet(.off) == bytes("28 05 11 00"))
        #expect(SonyCommands.buildAutomaticPowerOffGet() == bytes("26 05"))
    }

    @Test("Automatic power off replies decode, ignoring the last byte")
    func automaticPowerOffReads() {
        #expect(SonyCommands.decodeAutomaticPowerOff(bytes("29 05 10 00")) == .whenTakenOff)
        #expect(SonyCommands.decodeAutomaticPowerOff(bytes("27 05 11 01")) == .off)
    }

    @Test("The timed power-off values the XM6 rejects are not decoded", arguments: [
        "29 05 00 00", "29 05 01 00", "29 05 02 00", "29 05 03 00",
    ])
    func automaticPowerOffRejectsTimedValues(hex: String) {
        #expect(SonyCommands.decodeAutomaticPowerOff(bytes(hex)) == nil)
    }

    // MARK: Pause when taken off

    @Test("Pause when taken off: the XM6 answers on 0xf7, and 0x00 means on")
    func pauseWhenTakenOff() {
        // A live capture showed the reply arriving as [0xf7, 0x01, value].
        #expect(SonyCommands.buildPauseWhenTakenOffGet() == bytes("f6 01"))
        #expect(SonyCommands.decodePauseWhenTakenOff(bytes("f7 01 00")) == true)
        #expect(SonyCommands.decodePauseWhenTakenOff(bytes("f7 01 01")) == false)
        #expect(SonyCommands.decodePauseWhenTakenOff(bytes("f7 01 02")) == nil)
        #expect(SonyCommands.buildPauseWhenTakenOffSet(true) == bytes("f8 01 00"))
        #expect(SonyCommands.buildPauseWhenTakenOffSet(false) == bytes("f8 01 01"))
    }

    // MARK: Speak-to-Chat

    @Test("Speak-to-Chat on/off is inverted on the wire")
    func speakToChatEnabled() {
        #expect(SonyCommands.buildSpeakToChatEnabledGet() == bytes("f6 0c"))
        #expect(SonyCommands.buildSpeakToChatEnabledSet(true) == bytes("f8 0c 00 01"))
        #expect(SonyCommands.buildSpeakToChatEnabledSet(false) == bytes("f8 0c 01 01"))
        #expect(SonyCommands.decodeSpeakToChatEnabled(bytes("f7 0c 00 01")) == true)
        #expect(SonyCommands.decodeSpeakToChatEnabled(bytes("f9 0c 01 01")) == false)
    }

    @Test("Speak-to-Chat sensitivity and timeout")
    func speakToChatConfig() {
        #expect(SonyCommands.buildSpeakToChatConfigGet() == bytes("fa 0c"))
        #expect(SonyCommands.buildSpeakToChatConfigSet(SpeakToChatConfigState(sensitivity: .low, timeout: .long))
            == bytes("fc 0c 02 02"))
        #expect(SonyCommands.decodeSpeakToChatConfig(bytes("fb 0c 01 03"))
            == SpeakToChatConfigState(sensitivity: .high, timeout: .off))
        #expect(SonyCommands.decodeSpeakToChatConfig(bytes("fb 0c 03 00")) == nil) // no sensitivity 0x03
    }

    // MARK: Listening mode

    @Test("Background Music and Cinema are inverted on the wire: 0x00 means on")
    func listeningModeWrites() {
        #expect(SonyCommands.buildBGMModeGet() == bytes("e6 09"))
        #expect(SonyCommands.buildBGMModeSet(enabled: true, roomSize: .large) == bytes("e8 09 00 02"))
        #expect(SonyCommands.buildBGMModeSet(enabled: false, roomSize: .small) == bytes("e8 09 01 00"))
        #expect(SonyCommands.buildUpmixCinemaGet() == bytes("e6 04"))
        #expect(SonyCommands.buildUpmixCinemaSet(enabled: true) == bytes("e8 04 00"))
        #expect(SonyCommands.buildUpmixCinemaSet(enabled: false) == bytes("e8 04 01"))
    }
}
