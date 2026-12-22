# Changelog

## 2.0.1 — 2026-12-22

### Fixed

- XM6 Control no longer quits when another Bluetooth device connects to the Mac

## 2.0 — 2026-12-09

The first release of this version of XM6 Control. It builds on the original project's 1.0 and on the macOS 26 redesign from its pull request #6.

### New

- A Liquid Glass interface for macOS 26
- A widget for the desktop and Notification Center, in three sizes, with buttons for noise control, listening mode and the equalizer. It replaces the floating desktop widget
- Automatic connection: the app connects whenever the headphones connect to the Mac, and its menu bar icon comes and goes with them
- The battery percentage next to the menu bar icon, and a notification at 20% and again at 10%
- A keyboard shortcut of your choice that switches noise control from any app
- 15 actions for the Shortcuts app: noise control, listening mode, equalizer, saved equalizer profiles and battery level
- Italian, following the language of the Mac
- Settings in three tabs: General, Headphones and Advanced

### Changed

- When the headphones connect with noise control off, the app turns on Noise Canceling. This can be turned off in Settings → Headphones
- The app runs natively on Intel Macs as well as on Apple silicon
- The main window opens tall enough to show the whole dashboard

### Fixed

- The app and the widget follow noise control changes made with the button on the headphones
- The list of connected devices no longer keeps loading when the headphones don't answer, and offers to try again
- The menu bar panel closes when it opens the main window
- A battery level outside 0–100% is no longer shown as is

### Security

- The app and the widget are signed with the Hardened Runtime, so another program can't load its own code into them and use their Bluetooth permission
