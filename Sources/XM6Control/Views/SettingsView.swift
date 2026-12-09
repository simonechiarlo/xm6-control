import ServiceManagement
import SonyHeadphonesKit
import SwiftUI

/// App preferences, in the standard ⌘, window rather than as checkboxes under the
/// headphone controls they have nothing to do with. Split into tabs, as in the
/// Settings of Apple's own apps, so that no page is taller than a small screen. As
/// there too, each label says what the option does, with no description under it;
/// the README has the details.
struct SettingsView: View {
    /// Settings reopens on the tab used last, as Apple's apps do.
    @AppStorage("settingsTab") private var selection = SettingsTab.general

    var body: some View {
        TabView(selection: $selection) {
            Tab("General", systemImage: "gearshape", value: .general) {
                GeneralSettings()
            }
            Tab("Headphones", systemImage: "headphones", value: .headphones) {
                HeadphonesSettings()
            }
            Tab("Advanced", systemImage: "gearshape.2", value: .advanced) {
                AdvancedSettings()
            }
        }
    }
}

enum SettingsTab: String {
    case general
    case headphones
    case advanced
}

/// One tab's page: a grouped form at the width all tabs share and as tall as its
/// content, so switching tabs changes only the window's height.
private struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .frame(width: 460)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// How the app starts and where it shows up.
private struct GeneralSettings: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        SettingsPage {
            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
            } footer: {
                // Only when there is something left to do.
                if settings.launchAtLoginStatus == .requiresApproval {
                    HStack {
                        Text("Allow XM6 Control in Login Items to finish turning this on.")
                        Button("Open Login Items") {
                            SMAppService.openSystemSettingsLoginItems()
                        }
                        .buttonStyle(.link)
                    }
                } else if let error = settings.launchAtLoginError {
                    Text(error).foregroundStyle(.red)
                }
            }

            Section {
                Toggle("Show only in the menu bar", isOn: $settings.menuBarOnly)
                Toggle("Show the menu bar icon only while connected", isOn: $settings.menuBarIconOnlyWhenConnected)
                Toggle("Show the battery level next to the icon", isOn: $settings.showsBatteryInMenuBar)
            }

            Section("Widget") {
                LabeledContent("Desktop & Notification Center") {
                    Text("Edit Widgets\u{2026}, then XM6 Control")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// What the app does with the headphones on its own: when they connect, when the
/// battery runs low, and from the keyboard.
private struct HeadphonesSettings: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        SettingsPage {
            Section {
                Toggle("Turn on noise control when connecting", isOn: $settings.appliesConnectDefaults)
                Toggle("Warn when the battery is low", isOn: $settings.warnsWhenBatteryLow)
            }

            Section("Keyboard Shortcut") {
                LabeledContent("Switch noise control") {
                    ShortcutRecorder(shortcut: $settings.noiseControlShortcut)
                }
            }
        }
    }
}

/// For reporting a problem: the protocol log and the protocol version in use.
private struct AdvancedSettings: View {
    @EnvironmentObject private var controller: HeadphonesController
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        SettingsPage {
            Section("Diagnostics") {
                Toggle("Write protocol log", isOn: $settings.protocolLoggingEnabled)
                LabeledContent("Protocol") { Text(protocolText) }
            }
        }
    }

    private var protocolText: LocalizedStringResource {
        switch controller.protocolVersion {
        case .v2: return "Sony v2"
        case .v1: return "Sony v1"
        case .unknown: return "Not identified"
        }
    }
}
