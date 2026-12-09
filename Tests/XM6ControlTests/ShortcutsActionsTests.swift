import Foundation
import SonyHeadphonesKit
import Testing
@testable import XM6Control

/// The actions run against a demo session: connected, and nothing is sent anywhere.
@MainActor
@Suite("Shortcuts actions", .serialized)
struct ShortcutsActionsTests {
    let controller = HeadphonesController()

    init() {
        controller.loadDemoState()
        ShortcutsTarget.controller = controller
        ShortcutsTarget.connectionWait = .zero
    }

    @Test("The noise control actions switch the mode")
    func noiseControl() async throws {
        _ = try await TurnOnAmbientSoundAction().perform()
        #expect(controller.ambientSound?.mode == .ambientSound)
        _ = try await TurnOffNoiseControlAction().perform()
        #expect(controller.ambientSound?.mode == .off)
        _ = try await TurnOnNoiseCancelingAction().perform()
        #expect(controller.ambientSound?.mode == .noiseCancelling)
    }

    @Test("Switch Noise Control moves on to the next mode and keeps the ambient level")
    func switchNoiseControl() async throws {
        let level = controller.ambientSound?.level
        _ = try await SwitchNoiseControlAction().perform()
        #expect(controller.ambientSound?.mode == .ambientSound)
        #expect(controller.ambientSound?.level == level)
    }

    @Test("The listening mode and equalizer actions change those settings")
    func listeningModeAndEqualizer() async throws {
        _ = try await UseCinemaModeAction().perform()
        #expect(controller.listeningMode == .cinema)
        _ = try await UseBackgroundMusicModeAction().perform()
        #expect(controller.listeningMode == .backgroundMusic)
        _ = try await UseHeavyEqualizerAction().perform()
        #expect(controller.equalizer?.preset == .heavy)
        _ = try await TurnOffEqualizerAction().perform()
        #expect(controller.equalizer?.preset == .off)
    }

    @Test("The battery action reads the level the headphones reported")
    func batteryLevel() async throws {
        #expect(try await GetBatteryLevelAction.batteryLevel() == 72)
    }

    @Test("Without connected headphones an action fails with its own message")
    func notConnected() async {
        let disconnected = HeadphonesController()
        ShortcutsTarget.controller = disconnected
        await #expect(throws: ShortcutsError.self) {
            _ = try await TurnOnAmbientSoundAction().perform()
        }
    }

    @Test("Profiles are found by name regardless of case, accents and spaces")
    func profileLookup() {
        let profiles = [
            EqualizerProfile(id: UUID(), name: "Bass Boost", bands: Array(repeating: 1, count: 10)),
            EqualizerProfile(id: UUID(), name: "Caffè", bands: Array(repeating: 2, count: 10)),
        ]
        #expect(EqualizerProfileStore.profile(named: "bass boost", in: profiles)?.name == "Bass Boost")
        #expect(EqualizerProfileStore.profile(named: " CAFFE ", in: profiles)?.name == "Caffè")
        #expect(EqualizerProfileStore.profile(named: "Vocal", in: profiles) == nil)
    }
}
