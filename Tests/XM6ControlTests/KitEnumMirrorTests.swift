import SonyHeadphonesKit
import Testing
@testable import XM6Control
import XM6Shared

@Suite("The widget's mirrors of the kit's enums")
struct KitEnumMirrorTests {
    @Test("Every kit case converts to the widget's mirror and back")
    func roundTrips() {
        for mode in AmbientSoundMode.allCases {
            #expect(NoiseMode(mode).kitValue == mode)
        }
        for mode in ListeningMode.allCases {
            #expect(ListeningModeOption(mode).kitValue == mode)
        }
        for preset in EqualizerPreset.allCases {
            #expect(EqualizerOption(preset).kitValue == preset)
        }
    }

    /// A widget case without a kit counterpart would stop the app when the widget sent it.
    @Test("Every case the widget can send has a kit counterpart")
    func coversTheWidget() {
        #expect(Set(AmbientSoundMode.allCases.map(NoiseMode.init)) == Set(NoiseMode.allCases))
        #expect(Set(ListeningMode.allCases.map(ListeningModeOption.init)) == Set(ListeningModeOption.allCases))
        #expect(Set(EqualizerPreset.allCases.map(EqualizerOption.init)) == Set(EqualizerOption.allCases))
    }
}
