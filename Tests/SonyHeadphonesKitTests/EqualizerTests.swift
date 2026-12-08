import Testing
@testable import SonyHeadphonesKit

@Suite("Equalizer: presets and the 10-band custom curve")
struct EqualizerTests {
    @Test("A custom curve is written exactly as verified on a live WH-1000XM6")
    func buildsVerifiedCustomCurve() {
        // Written to a real XM6, which echoed it back and kept it on a later read.
        #expect(SonyCommands.buildEqualizerBandsSet(bands: [3, 2, 1, 0, -1, -2, -3, 0, 0, 0], subtype: 0x04)
            == bytes("58 04 a0 0a 09 08 07 06 05 04 03 06 06 06"))
    }

    @Test("Curves echoed back by a live WH-1000XM6 decode to the bands that were sent")
    func decodesVerifiedEchoes() {
        // The echo of the write above, on the notify opcode 0x59.
        #expect(SonyCommands.decodeEqualizer(bytes("59 04 a0 0a 09 08 07 06 05 04 03 06 06 06"))
            == EqualizerState(presetCode: 0xa0, bands: [3, 2, 1, 0, -1, -2, -3, 0, 0, 0], subtype: 0x04))
        // The Bass Boost profile, applied from the app.
        #expect(SonyCommands.decodeEqualizer(bytes("59 04 a0 0a 0b 0a 09 07 06 06 06 06 06 06"))
            == EqualizerState(presetCode: 0xa0, bands: [5, 4, 3, 1, 0, 0, 0, 0, 0, 0], subtype: 0x04))
    }

    @Test("Gains outside -6...+6 are clamped before writing")
    func clampsGains() {
        #expect(SonyCommands.buildEqualizerBandsSet(bands: [9, -9, 6, -6], subtype: 0x04)
            == bytes("58 04 a0 04 0c 00 0c 00"))
    }

    @Test("Presets are requested and selected with inquired type 0x04")
    func buildsPresetCommands() {
        #expect(SonyCommands.buildEqualizerGet() == bytes("56 04"))
        #expect(SonyCommands.buildEqualizerPresetSet(code: EqualizerPreset.heavy.rawValue, subtype: 0x04) == bytes("58 04 30 00"))
        #expect(SonyCommands.buildEqualizerPresetSet(code: EqualizerPreset.off.rawValue, subtype: 0x04) == bytes("58 04 00 00"))
    }

    @Test("A preset reply without bands decodes to its preset")
    func decodesPresetOnly() {
        let state = SonyCommands.decodeEqualizer(bytes("57 04 31 00"))
        #expect(state == EqualizerState(presetCode: 0x31, bands: [], subtype: 0x04))
        #expect(state?.preset == .clear)
    }

    @Test("Six-band replies from older firmware use an offset of 10")
    func decodesSixBands() {
        let state = SonyCommands.decodeEqualizer(bytes("57 00 10 06 0a 0b 09 0a 0a 0a"))
        #expect(state == EqualizerState(presetCode: 0x10, bands: [0, 1, -1, 0, 0, 0], subtype: 0x00))
        #expect(state?.preset == nil) // 0x10 is not one of the XM6 presets
    }

    @Test("A reply cut short keeps its preset but no bands")
    func decodesTruncatedBands() {
        #expect(SonyCommands.decodeEqualizer(bytes("59 04 a0 0a 09 08"))
            == EqualizerState(presetCode: 0xa0, bands: [], subtype: 0x04))
    }

    @Test("Replies with an unknown inquired type or too few bytes are rejected", arguments: [
        "57 01 31 00",
        "57 03 31 00",
        "57 04 31",
    ])
    func rejectsMalformed(hex: String) {
        #expect(SonyCommands.decodeEqualizer(bytes(hex)) == nil)
    }

    @Test("Every curve the app can write reads back unchanged", arguments: [
        [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        [5, 4, 3, 1, 0, 0, 0, 0, 0, 0],      // Bass Boost
        [-2, -1, 0, 2, 3, 3, 2, 0, -1, -1],  // Vocal
        [0, 0, 0, 0, 0, 0, 1, 3, 4, 5],      // Treble Boost
        [-6, 6, -6, 6, -6, 6, -6, 6, -6, 6], // both extremes
    ])
    func writeThenRead(bands: [Int]) {
        var echo = SonyCommands.buildEqualizerBandsSet(bands: bands, subtype: 0x04)
        echo[0] = 0x59 // the headphones echo a write back on the notify
        #expect(SonyCommands.decodeEqualizer(echo)?.bands == bands)
    }
}
