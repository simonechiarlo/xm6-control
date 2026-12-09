# XM6 Control

**A native macOS app for the Sony WH-1000XM6.** Control noise cancelling, ambient sound, equalizer, listening modes, and multipoint directly from your Mac. No Sony app required, no Electron, no cloud: just Swift, SwiftUI, and a direct Bluetooth connection to your headphones.

> Sony ships its Sound Connect companion app for iOS and Android, but not for macOS. This project fills that gap with a first-class Mac experience: a Liquid Glass interface, a menu bar panel, and a WidgetKit widget for the desktop and Notification Center, all speaking Sony's native headphone protocol over Bluetooth RFCOMM.

Based on [ruimartins23/xm6-control](https://github.com/ruimartins23/xm6-control), with the redesign and widget from [PR #6](https://github.com/ruimartins23/xm6-control/pull/6) by [yelloduxx](https://github.com/yelloduxx). See [Acknowledgements](#acknowledgements).

<p align="center">
  <img src="docs/screenshot.png" alt="XM6 Control dashboard showing ambient sound control, listening mode, equalizer, speak-to-chat and wearing detection" width="450">
</p>

---

## Features

| Feature | Status |
|---|---|
| Noise Canceling / Ambient Sound / Off | ✅ with ambient level slider (0–20) and Focus on Voice |
| Listening Mode (Standard / Background Music / Cinema) | ✅ including BGM room size (My Room / Living Room / Cafe) |
| Equalizer presets (Off, Heavy, Clear, Hard, Soft, Custom) | ✅ XM6-native preset codes |
| Custom equalizer | ✅ ten band faders, written live as you drag |
| Equalizer profiles | ✅ save, rename, update and switch named curves from the window or menu bar |
| Open at login | ✅ system-managed switch in Settings |
| Battery level + charging status | ✅ live updates, and the percentage next to the menu bar icon |
| Low battery notification | ✅ at 20% and again at 10% |
| Multipoint device list with names | ✅ shows all connected devices |
| Playback source switching ("Play here") | ✅ one click |
| Speak-to-Chat (sensitivity + resume timing) | ✅ |
| Wearing detection (pause when taken off) | ✅ |
| Automatic power off | ✅ |
| Menu bar quick controls | ✅ full control without opening the app |
| Automatic connection | ✅ connects when the headphones connect to the Mac; the menu bar icon comes and goes with them |
| Keyboard shortcut | ✅ one combination of your choice switches noise control from any app |
| Shortcuts app | ✅ 15 actions: noise control, listening mode, equalizer, saved profiles, battery level |
| Desktop & Notification Center widget | ✅ WidgetKit, small, medium and large: battery, noise control, listening mode and equalizer |
| Menu-bar-only mode | ✅ optional, hides the Dock icon; on by choice, not by default |
| Light and dark appearance | ✅ every surface tone resolves per system appearance |
| Adaptive layout | ✅ two columns in a wide window, one in a narrow one |

The app is **event-driven**: 0% CPU at idle, no polling, negligible battery impact. Nothing animates continuously; motion is limited to feedback on your own input and to state changes.

## Install

1. Download the disk image, **XM6-Control-<version>.dmg**, from the [latest release](https://github.com/simonechiarlo/xm6-control/releases/latest).
2. Open it and drag **XM6 Control** onto **Applications**.
3. Open XM6 Control from Applications. The app isn't notarized by Apple, which takes a paid developer account, so the first time macOS says it can't verify it. Click **Done**, open **System Settings → Privacy & Security**, and click **Open Anyway** next to the message about XM6 Control. macOS asks for your password and remembers the choice.
4. Click **Allow** when macOS asks for Bluetooth access. To have XM6 Control start with your Mac, turn on **Open at login** in Settings (⌘,).

It needs macOS 26 or later, on an Apple silicon or Intel Mac, and the headphones paired in **System Settings → Bluetooth**.

To update, replace the app in Applications with the one from the new release. macOS asks again as in steps 3 and 4, because each build has a signature of its own.

Each release lists the SHA-256 checksum of its disk image in **SHA256SUMS.txt**. To compare, run `shasum -a 256 ~/Downloads/XM6-Control-*.dmg` in Terminal.

## Using XM6 Control

### Window or menu bar

<p align="center">
  <img src="docs/menu-bar.png" alt="The menu bar panel with noise control, listening mode and equalizer" width="330">
</p>

By default XM6 Control behaves like a normal Mac app: a Dock icon, and a window when you open it. While the headphones are connected, the menu bar panel is there too, so quick changes never need the window.

The app connects by itself whenever the headphones connect to the Mac, for example when you turn them on, and its menu bar icon comes and goes with them, the way the AirPods icon does. To keep the icon in the menu bar all the time, turn off **Show the menu bar icon only while connected** in Settings (⌘,) → General.

If you would rather it stay out of the way entirely, turn on **Show only in the menu bar** in Settings → General. That drops the Dock icon and the app-switcher entry, and the menu bar panel becomes the whole interface. The panel's gear button opens the same Settings window, so turning it off brings the window and Dock icon back. With the headphones off, open XM6 Control from Applications or Spotlight to reach its window.

### Equalizer profiles

Use **Save Current…** in Sound to save the curve reported by the headphones. Click a profile to apply it, or use its menu to rename, update or delete it. Profiles are stored on this Mac and can also be applied from the menu bar equalizer menu. Applying one replaces the headphones' single custom curve. Bass Boost, Vocal and Treble Boost are included as starting points.

### Noise control when connecting

When the headphones connect with noise control off, XM6 Control switches them to Noise Canceling, and it raises an Ambient Sound level of 0 to 15. Only that first report is adjusted: changes made on the headphones afterwards are left alone. Turn off **Turn on noise control when connecting** in Settings (⌘,) → Headphones to keep the headphones exactly as they connect.

### Battery

The battery percentage sits next to the menu bar icon, and a notification warns when the headphones reach 20%, and again at 10%. Once the headphones have charged, the warnings start over. macOS asks once whether XM6 Control may show notifications. **Show the battery level next to the icon** is in Settings → General, **Warn when the battery is low** in Settings → Headphones.

### Keyboard shortcut

In Settings → Headphones, click **Record Shortcut** and type a combination that includes ⌘, ⌥ or ⌃, for example ⌃⌥⌘N. From then on it works in any app: each press moves noise control on to the next mode (Noise Canceling, Ambient Sound, Off), and a small indicator near the top of the screen shows the new one. There is no default combination, so it can't clash with another app's, and it needs no Accessibility permission.

### Shortcuts

XM6 Control adds actions to the Shortcuts app, for a shortcut of your own or an automation, for example one that turns on Noise Canceling when a Focus starts. Search for XM6 Control in the Shortcuts app to find them:

- **Turn On Noise Canceling**, **Turn On Ambient Sound**, **Turn Off Noise Control**, and **Switch Noise Control**, which moves on to the next mode
- **Use Standard Listening Mode**, **Use Background Music Mode**, **Use Cinema Mode**
- **Turn Off Equalizer**, and **Use Heavy, Clear, Hard, Soft or Custom Equalizer**
- **Apply Equalizer Profile**, which takes the name of a saved profile
- **Get Headphones Battery Level**, which gives the percentage as a number

The actions run in the app, which Shortcuts starts if it isn't running, and they wait up to ten seconds for headphones that are still connecting.

### Widget

<p align="center">
  <img src="docs/widgets.png" alt="Small, medium and large XM6 widgets on the desktop" width="720">
</p>

Right-click the desktop (or open Notification Center) and choose **Edit Widgets**, then pick **XM6 Control**. The small widget shows battery and the noise mode with three buttons. The medium one adds the product shot and a listening mode switch. The large one adds the equalizer presets.

The widget runs in its own sandbox and can't hold the Bluetooth connection, so the app has to be running: it writes the current state to `~/Library/Application Support/XM6 Control/Widget/`, and the widget's buttons drop a command there that the app carries out. An app-group container would be the usual channel, but macOS keeps an ad-hoc-signed app out of one, so this needs no paid developer account.

To work on the interface without the headphones, launch with `--demo`: it fills in a connected state and sends nothing over Bluetooth. Add `--dark` to force the dark appearance.

### Languages

XM6 Control is available in English and Italian and follows the language set in **System Settings → General → Language & Region**. To use another language for XM6 Control only, add the app under **Applications** in that same pane.

Every text is in a String Catalog: `Localizable.xcstrings` in the app, the widget, `SonyHeadphonesKit` and `XM6Shared`, plus `InfoPlist.xcstrings` for the Bluetooth permission prompt. A new language only needs its translations added there, for example by opening the catalogs in Xcode.

## Building from source

You need:

- macOS 26 or later (built and tested on macOS 27)
- Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The Command Line Tools alone are not enough: the widget extension can only be built by `xcodebuild`, and the SwiftUI macros the app uses ship only with Xcode
- A Sony WH-1000XM6 paired in **System Settings → Bluetooth**

```sh
git clone https://github.com/simonechiarlo/xm6-control.git
cd xm6-control
./Scripts/build_app.sh
open ".build/XM6 Control.app"
```

That's it. The script generates the Xcode project, builds the app with its widget extension, generates the app icon, and signs the bundle. Drag `XM6 Control.app` to `/Applications` if you want it permanent, and turn on **Open at login** in Settings (⌘,) to start it when you log in.

On first launch macOS asks for Bluetooth permission. Click **Allow**. Make sure the headphones are powered on and connected as an audio device before hitting **Try Again** if the first connection races.

### Avoiding permission re-prompts across rebuilds

Ad-hoc-signed apps get a new identity every build, so macOS re-asks for Bluetooth each rebuild. To fix this permanently, create a self-signed signing certificate once:

1. **Keychain Access → Certificate Assistant → Create a Certificate…**
2. Name: `XM6Dev` · Identity Type: *Self-Signed Root* · Certificate Type: **Code Signing**
3. Rebuild. The script detects `XM6Dev` automatically and uses it from then on.

The trade-off: once `codesign` may use the certificate, any program running under your account can sign itself as XM6 Control with it and inherit the Bluetooth permission. An ad-hoc signature ties the permission to one exact build instead, so on the Mac you use every day, the release build and an occasional prompt are the safer choice.

### Artwork

`Sources/XM6Control/Resources/headphones.png` drives two things: the image at the top of the dashboard, and the app icon. The build script trims it to its opaque bounds and generates `AppIcon.icns` from it, so the Dock icon is the headphones themselves. A checkout without that file falls back to original vector artwork for both.

To use a photo of your own headphones instead, replace that file (a real PNG with a transparent background, not a WebP), or drop one at `~/Library/Application Support/XM6 Control/headphones.png` to change the in-app image without a rebuild.

The menu bar icon is drawn rather than taken from the photo. A menu bar image has to be a template, which keeps only its alpha, and the photo's three-quarter view collapses into a featureless blob at that size.

### Releasing

1. Set `MARKETING_VERSION`, and raise `CURRENT_PROJECT_VERSION`, in `project.yml`. Add a section for the new version to `CHANGELOG.md`.
2. Commit, then tag the commit with the version and push the tag: `git tag v2.1 && git push origin v2.1`.

The Release workflow then builds the universal app, checks its signature and architectures, and publishes a GitHub release with the disk image, its checksum, and the version's section of the changelog. Started by hand from the Actions tab, it rehearses all of that without publishing. `./Scripts/make_dmg.sh` builds the same disk image locally, in `dist/`.

## Architecture

The library, the app and the widget are separate targets:

```
Sources/
├── SonyHeadphonesKit/          # Protocol + transport library (no UI)
│   ├── Protocol/
│   │   ├── SonyMessage.swift   #   Frame encode/decode, escaping, checksum
│   │   ├── FrameParser.swift   #   Streaming frame reassembly
│   │   ├── Opcodes.swift       #   Command opcode tables (both message tables)
│   │   ├── Commands.swift      #   Payload builders + validating decoders
│   │   ├── HeadphonesEvent.swift # Typed events from raw payloads
│   │   └── Hex.swift           #   Bytes as hex text, for the log and the probes
│   ├── Models/                 #   AmbientSoundState, EqualizerPreset, ...
│   ├── Bluetooth/
│   │   ├── RFCOMMConnection.swift # IOBluetooth RFCOMM channel management
│   │   ├── HeadphonesTransport.swift # What the controller needs from a connection
│   │   └── HeadphonesWatcher.swift # Notices the headphones connecting to the Mac
│   ├── HeadphonesController.swift # Session orchestration, ACK/sequence, state
│   ├── HeadphonesController+AutomaticConnection.swift # Connects when they do
│   └── ProtocolLog.swift       #   Optional hex-dump debug log
├── XM6Shared/                  # State and commands shared by the app and the widget
├── XM6Control/                 # SwiftUI app
│   ├── XM6ControlApp.swift     #   Main window + menu bar extra + Settings
│   ├── AppSettings.swift       #   The app's own preferences
│   ├── WidgetBridge.swift      #   Publishes state to the widget, runs its commands
│   ├── ShortcutsActions.swift  #   Actions for the Shortcuts app
│   ├── GlobalShortcut.swift    #   The keyboard shortcut that works in any app
│   ├── BatteryNotifier.swift   #   Low battery notification
│   └── Views/                  #   Dashboard sections, menu bar panel, Settings
├── XM6Widget/                  # WidgetKit extension (built by xcodebuild via project.yml)
└── XM6Probe/                   # Developer tool: sends raw payloads, prints replies
Tests/
├── SonyHeadphonesKitTests/     # Protocol tests
└── XM6ControlTests/            # App logic tests
```

### Protocol notes

The XM6 speaks Sony's proprietary MDR protocol over RFCOMM (service UUID `96CC203E-5068-46ad-B32D-E316F5E069BA`): framed messages with an alternating sequence bit, per-frame ACKs, and two independent opcode tables. The XM6 generation moved several features to new command families relative to older 1000X models: the equalizer answers a different inquired type, wearing detection moved to the SYSTEM family, and multipoint management lives on the second message table. All command layouts used here were verified against a live WH-1000XM6 (firmware 3.x) via the built-in protocol log.

Turn on **Write protocol log** in Settings → Advanced to capture a hex transcript of every frame at `~/Library/Application Support/XM6 Control/protocol.log`. That transcript is what makes adding features or supporting new firmware practical.

### Tests

`Tests/SonyHeadphonesKitTests` covers the protocol layer without Bluetooth: framing, escaping and checksum, frame reassembly (including the 8 KB cap on an incomplete frame), and every payload builder and decoder. Where a byte sequence was captured from a live WH-1000XM6, the tests use it as is. The same target runs `HeadphonesController` against simulated headphones: the handshake, one command at a time with its ACK, state updates, the adjustment on connect, automatic connection and disconnection. `Tests/XM6ControlTests` covers app logic that needs neither a window nor the headphones: the mapping between the kit's enums and the widget's, when to warn about a low battery, the Shortcuts actions, and recording the keyboard shortcut. Run them all with:

```sh
swift test
```

### Code style

[SwiftFormat](https://github.com/nicklockwood/SwiftFormat) and [SwiftLint](https://github.com/realm/SwiftLint) keep the code consistent, configured in `.swiftformat` and `.swiftlint.yml`. `./Scripts/lint.sh` checks the code, as CI does on every push, and `./Scripts/lint.sh --fix` reformats it. The first run downloads the exact tool versions the script pins and verifies their checksums.

## Troubleshooting

| Symptom | Fix |
|---|---|
| "Couldn't find a paired WH-1000XM6" | Pair the headphones in System Settings → Bluetooth first |
| Connect fails immediately | Make sure the headphones show as *Connected* (audio) in the Bluetooth menu, then Try Again |
| Stuck on "Connecting…", or "macOS reported no Bluetooth services" | Disconnect and reconnect the headphones. See [below](#stuck-on-connecting-disconnect-and-reconnect) |
| Bluetooth permission prompt after an update or a rebuild | Expected: each build has a signature of its own. Click **Allow**. For rebuilds, see the `XM6Dev` certificate above |
| A section shows "not reported" or "Device list unavailable" | That query wasn't answered; the other controls still work. Turn on the protocol log in Settings and open an issue with the log |
| Menu bar icon missing | It shows only while the headphones are connected, unless "Show the menu bar icon only while connected" is off in Settings → General. If the headphones are connected, the app may not be running: launch it again |
| No Dock icon and no window | "Show only in the menu bar" is enabled. Turn it off in Settings → General (gear button in the menu bar panel, or open the app from Applications) |
| The keyboard shortcut does nothing | macOS or another app may already use that combination. Record a different one in Settings → Headphones |
| No low battery notification | Allow notifications for XM6 Control in System Settings → Notifications |
| Widget says "Not Connected" | The app has to be running for the widget to work. Launch XM6 Control |
| Widget shows an old layout | macOS caches widgets. Remove the widget and add it again |

### Stuck on "Connecting…": disconnect and reconnect

Occasionally the headphones connect to macOS for **audio only**, without the rest of the Bluetooth profiles. Music plays normally, so everything looks fine, but the Sony control service isn't published, and there is nothing for the app to talk to.

You can confirm it:

```sh
system_profiler SPBluetoothDataType | grep -A6 "WH-1000XM6"
```

Look at the `Services:` line. A healthy link looks like this:

```
Services: 0x800039 < HFP AVRCP A2DP HID ACL >
```

A degraded one shows only `< A2DP ACL >`. In that state macOS reports **no service records at all** for the headphones, service discovery returns nothing, and no RFCOMM channel can be opened.

**The fix is to disconnect the headphones and reconnect them** from the Bluetooth menu, which makes macOS renegotiate the full set of profiles. If the `Services:` line still comes back short, remove the device in System Settings → Bluetooth and pair it again to force fresh service discovery.

This is a quirk of how the link is negotiated, not something the app can repair from its side: the profiles are already missing by the time it connects. What the app does do is stop waiting: it gives up after about 8 seconds, retries once, and then tells you what happened instead of spinning indefinitely.

## Acknowledgements

This project is based on [xm6-control](https://github.com/ruimartins23/xm6-control) by [ruimartins23](https://github.com/ruimartins23), released under the MIT License. It includes the macOS 26 redesign and the WidgetKit widget contributed by [yelloduxx](https://github.com/yelloduxx) in [ruimartins23/xm6-control#6](https://github.com/ruimartins23/xm6-control/pull/6). Thanks to both, and to everyone who contributed to the original project.

The original project in turn stands on the shoulders of the open-source Sony reverse-engineering community:

- [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge), the most battle-tested implementation of the Sony MDR protocol
- [SonyHeadphonesClient](https://github.com/Plutoberth/SonyHeadphonesClient) and the [mos9527 fork](https://github.com/mos9527/SonyHeadphonesClient), whose XM6 support documented the new-generation command families

## Disclaimer

This is an independent open-source project. It is not affiliated with, endorsed by, or supported by Sony. "Sony", "WH-1000XM6", and "Sound Connect" are trademarks of Sony Group Corporation. Use at your own risk.

## License

[MIT](LICENSE)
