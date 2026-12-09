import AppKit
import Carbon.HIToolbox

/// A key combination saved in Settings, such as ⌃⌥⌘N.
struct KeyboardShortcutSetting: Codable, Equatable {
    var keyCode: UInt16
    /// `NSEvent.ModifierFlags`, limited to ⌘, ⌥, ⌃ and ⇧.
    var modifiers: UInt
    /// How the combination is shown, for example "⌃⌥⌘N".
    var display: String

    static let allowedModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    init(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(Self.allowedModifiers).rawValue
        display = Self.symbols(for: modifiers) + key
    }

    /// The combination typed in `event`, or nil when it can't be a global shortcut:
    /// it needs ⌘, ⌥ or ⌃, since Shift alone would take over ordinary typing.
    init?(event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(Self.allowedModifiers)
        guard !modifiers.isDisjoint(with: [.command, .option, .control]),
              let key = Self.keyName(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers)
        else { return nil }
        self.init(keyCode: event.keyCode, modifiers: modifiers, key: key)
    }

    /// The modifiers in the Carbon form RegisterEventHotKey takes.
    var carbonModifiers: UInt32 {
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        return carbon
    }

    /// Modifier symbols in the order macOS menus use.
    static func symbols(for modifiers: NSEvent.ModifierFlags) -> String {
        (modifiers.contains(.control) ? "⌃" : "") + (modifiers.contains(.option) ? "⌥" : "")
            + (modifiers.contains(.shift) ? "⇧" : "") + (modifiers.contains(.command) ? "⌘" : "")
    }

    private static let namedKeys: [Int: String] = [
        kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ]

    static func keyName(keyCode: UInt16, characters: String?) -> String? {
        if keyCode == UInt16(kVK_Space) {
            return String(localized: "Space")
        }
        if let name = namedKeys[Int(keyCode)] {
            return name
        }
        guard let characters, !characters.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return characters.uppercased()
    }
}

/// A keyboard shortcut that works while any app is in front. It goes through the
/// system's hot key registration, which needs no Accessibility permission.
@MainActor
final class GlobalShortcut {
    static let shared = GlobalShortcut()

    /// What pressing the shortcut does.
    var action: (() -> Void)?

    private var shortcut: KeyboardShortcutSetting?
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    /// Makes `shortcut` the active one, replacing any other; nil removes it.
    func register(_ shortcut: KeyboardShortcutSetting?) {
        self.shortcut = shortcut
        resume()
    }

    /// Lets the keys through while Settings records a new combination.
    func suspend() {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }
    }

    func resume() {
        suspend()
        guard let shortcut else { return }
        installHandlerIfNeeded()
        // "XM6S", the hot key's signature among this app's.
        let id = EventHotKeyID(signature: 0x584d_3653, id: 1)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(shortcut.keyCode), shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0, &ref
        )
        if status == noErr {
            hotKey = ref
        }
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else { return }
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // Hot key events for the application target arrive on the main thread.
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { GlobalShortcut.shared.action?() }
            return noErr
        }, 1, &pressed, nil, &handler)
    }
}
