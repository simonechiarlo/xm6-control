@testable import SonyHeadphonesKit
import Testing

@Suite("Noise control adjustment when the headphones connect")
struct ConnectDefaultsTests {
    @Test("Noise control Off becomes Noise Cancelling, and an Ambient Sound level of 0 becomes 15")
    func adjusts() {
        let adjusted = HeadphonesController.adjustedForConnect(AmbientSoundState(mode: .off, level: 0, subtype: 0x17))
        #expect(adjusted == AmbientSoundState(mode: .noiseCancelling, level: 15, subtype: 0x17))
    }

    @Test("Anything else is left as it is", arguments: [
        AmbientSoundState(mode: .noiseCancelling, level: 15),
        AmbientSoundState(mode: .ambientSound, focusOnVoice: true, level: 7, subtype: 0x17),
        AmbientSoundState(mode: .noiseCancelling, level: 1, subtype: 0x15, hasWindNoiseByte: false),
    ])
    func leavesOthersAlone(state: AmbientSoundState) {
        #expect(HeadphonesController.adjustedForConnect(state) == state)
    }
}
