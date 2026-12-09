import AppKit
import ServiceManagement
import SonyHeadphonesKit
import SwiftUI

/// The app's own preferences, as opposed to the settings stored on the headphones.
/// They live in UserDefaults; the headphones kit never reads or writes them itself.
///
/// The menu-bar-only mode is applied at runtime rather than through `LSUIElement`
/// in the bundle: an `LSUIElement` app can never show a Dock icon or open a window
/// on launch, so the choice has to be a switchable activation policy instead of a
/// build-time fact.
@MainActor
final class AppSettings: ObservableObject {
    private static let menuBarOnlyKey = "menuBarOnly"
    /// The key the kit itself used before, so an existing choice carries over.
    private static let protocolLoggingKey = "protocolLoggingEnabled"
    private static let appliesConnectDefaultsKey = "appliesConnectDefaults"
    private static let menuBarIconOnlyWhenConnectedKey = "menuBarIconOnlyWhenConnected"
    private static let showsBatteryInMenuBarKey = "showsBatteryInMenuBar"
    private static let warnsWhenBatteryLowKey = "warnsWhenBatteryLow"
    private static let noiseControlShortcutKey = "noiseControlShortcut"

    /// `true` runs as a menu bar accessory: no Dock icon, no app-switcher entry, the
    /// menu bar panel is the whole interface. `false` is a normal Mac app.
    @Published var menuBarOnly: Bool {
        didSet {
            guard oldValue != menuBarOnly else { return }
            UserDefaults.standard.set(menuBarOnly, forKey: Self.menuBarOnlyKey)
            apply(openWindowIfNeeded: true)
        }
    }

    /// `true` shows the menu bar icon only while the headphones are connected, the way
    /// the AirPods icon comes and goes; `false` keeps it there all the time. On unless
    /// turned off.
    @Published var menuBarIconOnlyWhenConnected: Bool {
        didSet {
            UserDefaults.standard.set(menuBarIconOnlyWhenConnected, forKey: Self.menuBarIconOnlyWhenConnectedKey)
        }
    }

    /// Whether the headphones' battery percentage sits next to the menu bar icon. On
    /// unless turned off.
    @Published var showsBatteryInMenuBar: Bool {
        didSet {
            UserDefaults.standard.set(showsBatteryInMenuBar, forKey: Self.showsBatteryInMenuBarKey)
        }
    }

    /// Whether a notification warns when the headphones' battery reaches 20% and 10%.
    /// On unless turned off.
    @Published var warnsWhenBatteryLow: Bool {
        didSet {
            UserDefaults.standard.set(warnsWhenBatteryLow, forKey: Self.warnsWhenBatteryLowKey)
        }
    }

    /// A key combination that switches noise control from any app, or nil for none.
    /// There's no default, since any fixed combination could clash with another app.
    @Published var noiseControlShortcut: KeyboardShortcutSetting? {
        didSet {
            if let data = try? JSONEncoder().encode(noiseControlShortcut) {
                UserDefaults.standard.set(data, forKey: Self.noiseControlShortcutKey)
            }
            GlobalShortcut.shared.register(noiseControlShortcut)
        }
    }

    /// Whether the headphones session writes every frame to protocol.log.
    @Published var protocolLoggingEnabled: Bool {
        didSet {
            UserDefaults.standard.set(protocolLoggingEnabled, forKey: Self.protocolLoggingKey)
            controller?.protocolLoggingEnabled = protocolLoggingEnabled
        }
    }

    /// Whether noise control Off, or an Ambient Sound level of 0, is corrected when the
    /// headphones connect (`HeadphonesController.appliesConnectDefaults`). On unless
    /// turned off, which is how the app always behaved before this was a setting.
    @Published var appliesConnectDefaults: Bool {
        didSet {
            UserDefaults.standard.set(appliesConnectDefaults, forKey: Self.appliesConnectDefaultsKey)
            controller?.appliesConnectDefaults = appliesConnectDefaults
        }
    }

    /// The controller the headphone-related preferences are handed to; see `bind(to:)`.
    private weak var controller: HeadphonesController?

    /// Whether macOS starts the app at login. The system owns this (the person can
    /// also change it in System Settings → General → Login Items), so it is read
    /// back from `SMAppService` rather than stored here.
    @Published private(set) var launchAtLoginStatus: SMAppService.Status = .notRegistered
    @Published private(set) var launchAtLoginError: String?

    var launchAtLogin: Bool {
        launchAtLoginStatus == .enabled || launchAtLoginStatus == .requiresApproval
    }

    private var activeObserver: NSObjectProtocol?

    init() {
        menuBarOnly = UserDefaults.standard.bool(forKey: Self.menuBarOnlyKey)
        protocolLoggingEnabled = UserDefaults.standard.bool(forKey: Self.protocolLoggingKey)
        appliesConnectDefaults = UserDefaults.standard.object(forKey: Self.appliesConnectDefaultsKey) as? Bool ?? true
        menuBarIconOnlyWhenConnected =
            UserDefaults.standard.object(forKey: Self.menuBarIconOnlyWhenConnectedKey) as? Bool ?? true
        showsBatteryInMenuBar = UserDefaults.standard.object(forKey: Self.showsBatteryInMenuBarKey) as? Bool ?? true
        warnsWhenBatteryLow = UserDefaults.standard.object(forKey: Self.warnsWhenBatteryLowKey) as? Bool ?? true
        noiseControlShortcut = UserDefaults.standard.data(forKey: Self.noiseControlShortcutKey)
            .flatMap { try? JSONDecoder().decode(KeyboardShortcutSetting?.self, from: $0) } ?? nil
        refreshLaunchAtLogin()
        // Pick up a change made in System Settings while the app was in the background.
        activeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshLaunchAtLogin() }
        }
    }

    /// Hands the preferences that concern the headphones to the controller, now and
    /// whenever they change.
    func bind(to controller: HeadphonesController) {
        self.controller = controller
        controller.protocolLoggingEnabled = protocolLoggingEnabled
        controller.appliesConnectDefaults = appliesConnectDefaults
        GlobalShortcut.shared.action = { [weak controller] in
            if let mode = controller?.cycleNoiseControl() {
                NoiseControlHUD.show(mode)
            } else {
                NoiseControlHUD.showNotConnected()
            }
        }
        GlobalShortcut.shared.register(noiseControlShortcut)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = error.localizedDescription
        }
        refreshLaunchAtLogin()
    }

    func refreshLaunchAtLogin() {
        launchAtLoginStatus = SMAppService.mainApp.status
    }

    /// Pushes the current preference onto `NSApp`. Call once at launch, and it runs
    /// again automatically whenever the preference changes.
    ///
    /// - Parameter openWindowIfNeeded: when leaving menu-bar-only mode, bring the app
    ///   forward so the change is visible; there is otherwise no feedback that the
    ///   Dock icon came back.
    func apply(openWindowIfNeeded: Bool = false) {
        NSApp.setActivationPolicy(menuBarOnly ? .accessory : .regular)

        if !menuBarOnly, openWindowIfNeeded {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
