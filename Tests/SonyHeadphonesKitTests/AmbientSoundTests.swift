import Testing
@testable import SonyHeadphonesKit

@Suite("Ambient sound control: Noise Cancelling, Ambient Sound and Off")
struct AmbientSoundTests {
    // The XM6 reports changes made with its NC/AMB button with subtype 0x19, in a layout
    // captured from a live XM6 while cycling the button:
    // [0x69, 0x19, 0x01, onOff, ambientFlag, focusOnVoice, level, 0x00, 0x00]

    @Test("The XM6 button notify (subtype 0x19) decodes all three modes")
    func xm6ButtonNotify() {
        #expect(SonyCommands.decodeAmbientSound(bytes("69 19 01 01 00 00 0f 00 00"))
            == AmbientSoundState(mode: .noiseCancelling, focusOnVoice: false, level: 15, subtype: 0x17))
        #expect(SonyCommands.decodeAmbientSound(bytes("69 19 01 01 01 01 0a 00 00"))
            == AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 10, subtype: 0x17))
        #expect(SonyCommands.decodeAmbientSound(bytes("69 19 01 00 00 00 14 00 00"))
            == AmbientSoundState(mode: .off, focusOnVoice: false, level: 20, subtype: 0x17))
    }

    @Test("The XM6 button notify reaches the app as an ambient sound event")
    func xm6ButtonNotifyEvent() {
        #expect(event("69 19 01 01 01 00 05 00 00")
            == .ambientSound(AmbientSoundState(mode: .ambientSound, focusOnVoice: false, level: 5, subtype: 0x17)))
    }

    @Test("A state read from the XM6 notify is written back with subtype 0x17")
    func xm6NotifyWriteBack() throws {
        let state = try #require(SonyCommands.decodeAmbientSound(bytes("69 19 01 01 01 01 0a 00 00")))
        #expect(SonyCommands.buildAmbientSoundSet(state) == bytes("68 17 01 01 01 01 0a"))
    }

    @Test("Invalid XM6 button notifies are rejected", arguments: [
        "69 19 01 02 00 00 0a 00 00", // on/off byte out of range
        "69 19 01 01 02 00 0a 00 00", // ambient flag out of range
        "69 19 01 01 01 02 0a 00 00", // focus-on-voice is not a boolean
        "69 19 01 01 01 00 15 00 00", // level 21, above the maximum of 20
        "69 19 01 01 01 00 0a 00",    // one byte short
    ])
    func rejectsInvalidXM6Notify(hex: String) {
        #expect(SonyCommands.decodeAmbientSound(bytes(hex)) == nil)
    }

    @Test("Replies in the older layouts (subtypes 0x15, 0x17 and 0x22) decode")
    func olderLayouts() {
        // 0x15: [opcode, 0x15, 0x01, onOff, ambientFlag, focusOnVoice, level]
        #expect(SonyCommands.decodeAmbientSound(bytes("67 15 01 01 00 00 0f"))
            == AmbientSoundState(mode: .noiseCancelling, focusOnVoice: false, level: 15, subtype: 0x15))
        #expect(SonyCommands.decodeAmbientSound(bytes("67 15 01 01 01 01 14"))
            == AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 20, subtype: 0x15))
        #expect(SonyCommands.decodeAmbientSound(bytes("67 15 01 00 00 00 00"))
            == AmbientSoundState(mode: .off, focusOnVoice: false, level: 0, subtype: 0x15))
        // 0x17 with the extra wind-noise byte before focus-on-voice.
        #expect(SonyCommands.decodeAmbientSound(bytes("67 17 01 01 01 02 00 0a"))
            == AmbientSoundState(mode: .ambientSound, focusOnVoice: false, level: 10, subtype: 0x17, hasWindNoiseByte: true))
        // Wind noise reduction (0x03) has no mode of its own here, so it reads as Noise Cancelling.
        #expect(SonyCommands.decodeAmbientSound(bytes("67 17 01 01 01 03 00 0a"))
            == AmbientSoundState(mode: .noiseCancelling, focusOnVoice: false, level: 10, subtype: 0x17, hasWindNoiseByte: true))
        // 0x22 is the variant without noise cancelling: "on" always means Ambient Sound.
        #expect(SonyCommands.decodeAmbientSound(bytes("67 22 01 01 00 01 08"))
            == AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 8, subtype: 0x22))
    }

    @Test("Malformed replies are rejected", arguments: [
        "67 16 01 01 00 00 0f",       // unknown subtype
        "67 15 01 02 00 00 0f",       // on/off byte out of range
        "67 15 01 01 00 05 0f",       // focus-on-voice is not a boolean
        "67 15 01 01 00 00 15",       // level 21
        "67 15 01 01 00",             // too short
        "67 15 01 01 00 00 0f 00 00", // too long for this layout
    ])
    func rejectsMalformedReplies(hex: String) {
        #expect(SonyCommands.decodeAmbientSound(bytes(hex)) == nil)
    }

    @Test("Requests and writes use the layout the headphones reported")
    func buildsCommands() {
        #expect(SonyCommands.buildAmbientSoundGet() == bytes("66 15"))
        #expect(SonyCommands.buildAmbientSoundGet(subtype: 0x17) == bytes("66 17"))
        #expect(SonyCommands.buildAmbientSoundSet(AmbientSoundState(mode: .noiseCancelling, level: 15, subtype: 0x15))
            == bytes("68 15 01 01 00 00 0f"))
        #expect(SonyCommands.buildAmbientSoundSet(AmbientSoundState(mode: .off, level: 0, subtype: 0x15))
            == bytes("68 15 01 00 00 00 00"))
        #expect(SonyCommands.buildAmbientSoundSet(
            AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 20, subtype: 0x17, hasWindNoiseByte: true)
        ) == bytes("68 17 01 01 01 02 01 14"))
    }

    @Test("The writer and the reader agree on the layout", arguments: [
        AmbientSoundState(mode: .noiseCancelling, focusOnVoice: false, level: 15, subtype: 0x15),
        AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 20, subtype: 0x15),
        AmbientSoundState(mode: .off, focusOnVoice: false, level: 0, subtype: 0x15),
        AmbientSoundState(mode: .ambientSound, focusOnVoice: false, level: 7, subtype: 0x17),
        AmbientSoundState(mode: .noiseCancelling, focusOnVoice: false, level: 15, subtype: 0x17, hasWindNoiseByte: true),
        AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 3, subtype: 0x17, hasWindNoiseByte: true),
    ])
    func writeThenRead(state: AmbientSoundState) {
        var reply = SonyCommands.buildAmbientSoundSet(state)
        reply[0] = 0x67 // the same layout, under the RET opcode
        #expect(SonyCommands.decodeAmbientSound(reply) == state)
    }
}
