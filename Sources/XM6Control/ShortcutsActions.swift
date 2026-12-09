import AppIntents
import SonyHeadphonesKit

// Actions for the Shortcuts app. Each one does a single thing and has no choice to
// make: an action with a picker (an AppEnum parameter) fails in this ad-hoc signed
// app, as WidgetIntents.swift explains, while a plain text parameter works.

/// What the actions work on: the app's own session with the headphones.
@MainActor
enum ShortcutsTarget {
    weak static var controller: HeadphonesController?
    weak static var profiles: EqualizerProfileStore?
    /// How long an action waits for headphones that are still connecting, for example
    /// when Shortcuts has just launched the app.
    static var connectionWait: Duration = .seconds(10)

    static func connectedController() async throws -> HeadphonesController {
        let clock = ContinuousClock()
        let deadline = clock.now + connectionWait
        while true {
            if let controller, controller.connectionState == .connected {
                return controller
            }
            guard clock.now < deadline else { throw ShortcutsError.notConnected }
            try await Task.sleep(for: .milliseconds(250))
        }
    }
}

enum ShortcutsError: Error, CustomLocalizedStringResourceConvertible {
    case notConnected
    case batteryNotReported
    case noProfile(named: String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notConnected: "The headphones aren’t connected."
        case .batteryNotReported: "The headphones haven’t reported their battery level yet."
        case .noProfile(let name): "There’s no equalizer profile called “\(name)”."
        }
    }
}

/// An action that changes one setting on the headphones.
protocol HeadphonesAction: AppIntent {
    @MainActor func apply(to controller: HeadphonesController)
}

@MainActor
extension HeadphonesAction {
    func perform() async throws -> some IntentResult {
        let controller = try await ShortcutsTarget.connectedController()
        apply(to: controller)
        return .result()
    }
}

// MARK: - Noise control

struct TurnOnNoiseCancelingAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Turn On Noise Canceling"
    static var description: IntentDescription { IntentDescription("Switches the headphones to Noise Canceling.") }
    func apply(to controller: HeadphonesController) { controller.setNoiseControl(.noiseCancelling) }
}

struct TurnOnAmbientSoundAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Turn On Ambient Sound"
    static var description: IntentDescription { IntentDescription("Switches the headphones to Ambient Sound.") }
    func apply(to controller: HeadphonesController) { controller.setNoiseControl(.ambientSound) }
}

struct TurnOffNoiseControlAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Turn Off Noise Control"
    static var description: IntentDescription { IntentDescription("Turns off both Noise Canceling and Ambient Sound.") }
    func apply(to controller: HeadphonesController) { controller.setNoiseControl(.off) }
}

struct SwitchNoiseControlAction: AppIntent {
    static let title: LocalizedStringResource = "Switch Noise Control"
    static var description: IntentDescription {
        IntentDescription("Moves on to the next mode: Noise Canceling, Ambient Sound, Off.")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let controller = try await ShortcutsTarget.connectedController()
        let mode = controller.cycleNoiseControl() ?? .noiseCancelling
        return .result(dialog: IntentDialog(Self.name(of: mode)))
    }

    static func name(of mode: AmbientSoundMode) -> LocalizedStringResource {
        switch mode {
        case .noiseCancelling: "Noise Canceling"
        case .ambientSound: "Ambient Sound"
        case .off: "Off"
        }
    }
}

// MARK: - Listening mode

struct UseStandardListeningModeAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Standard Listening Mode"
    func apply(to controller: HeadphonesController) { controller.setListeningMode(.standard) }
}

struct UseBackgroundMusicModeAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Background Music Mode"
    func apply(to controller: HeadphonesController) { controller.setListeningMode(.backgroundMusic) }
}

struct UseCinemaModeAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Cinema Mode"
    func apply(to controller: HeadphonesController) { controller.setListeningMode(.cinema) }
}

// MARK: - Equalizer

struct TurnOffEqualizerAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Turn Off Equalizer"
    func apply(to controller: HeadphonesController) { controller.setEqualizerPreset(.off) }
}

struct UseHeavyEqualizerAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Heavy Equalizer"
    func apply(to controller: HeadphonesController) { controller.setEqualizerPreset(.heavy) }
}

struct UseClearEqualizerAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Clear Equalizer"
    func apply(to controller: HeadphonesController) { controller.setEqualizerPreset(.clear) }
}

struct UseHardEqualizerAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Hard Equalizer"
    func apply(to controller: HeadphonesController) { controller.setEqualizerPreset(.hard) }
}

struct UseSoftEqualizerAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Soft Equalizer"
    func apply(to controller: HeadphonesController) { controller.setEqualizerPreset(.soft) }
}

struct UseCustomEqualizerAction: HeadphonesAction {
    static let title: LocalizedStringResource = "Use Custom Equalizer"
    func apply(to controller: HeadphonesController) { controller.setEqualizerPreset(.custom) }
}

struct ApplyEqualizerProfileAction: AppIntent {
    static let title: LocalizedStringResource = "Apply Equalizer Profile"
    static var description: IntentDescription {
        IntentDescription("Puts one of the equalizer profiles saved in XM6 Control on the headphones.")
    }

    @Parameter(title: "Profile name")
    var name: String

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let profile = ShortcutsTarget.profiles?.profile(named: name) else {
            throw ShortcutsError.noProfile(named: name)
        }
        let controller = try await ShortcutsTarget.connectedController()
        controller.setEqualizerBands(profile.bands)
        return .result()
    }
}

// MARK: - Battery

struct GetBatteryLevelAction: AppIntent {
    static let title: LocalizedStringResource = "Get Headphones Battery Level"
    static var description: IntentDescription { IntentDescription("Gives the headphones’ battery level, in percent.") }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let level = try await Self.batteryLevel()
        return .result(value: level, dialog: IntentDialog("\(level)%"))
    }

    /// The battery level, waiting a moment for headphones that have only just
    /// connected and haven't reported it yet.
    @MainActor
    static func batteryLevel() async throws -> Int {
        let controller = try await ShortcutsTarget.connectedController()
        for _ in 0..<12 where controller.battery == nil {
            try await Task.sleep(for: .milliseconds(250))
        }
        guard let level = controller.battery?.level else { throw ShortcutsError.batteryNotReported }
        return level
    }
}
