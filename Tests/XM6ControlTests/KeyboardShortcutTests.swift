import AppKit
import Carbon.HIToolbox
import Testing
@testable import XM6Control

@MainActor
@Suite("Recording a keyboard shortcut")
struct KeyboardShortcutTests {
    func keyDown(_ characters: String, keyCode: Int, modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: UInt16(keyCode)
        ))
    }

    @Test("A combination with Command, Option or Control is recorded and shown as macOS shows it")
    func recordsCombination() throws {
        let shortcut = try #require(KeyboardShortcutSetting(
            event: keyDown("n", keyCode: kVK_ANSI_N, modifiers: [.command, .option, .control])
        ))
        #expect(shortcut.display == "⌃⌥⌘N")
        #expect(shortcut.keyCode == UInt16(kVK_ANSI_N))
        #expect(shortcut.carbonModifiers == UInt32(cmdKey | optionKey | controlKey))
    }

    @Test("Special keys get their symbol")
    func specialKeys() throws {
        let arrow = try #require(KeyboardShortcutSetting(
            event: keyDown("", keyCode: kVK_RightArrow, modifiers: [.control, .shift])
        ))
        #expect(arrow.display == "⌃⇧→")
        #expect(arrow.carbonModifiers == UInt32(controlKey | shiftKey))
        let function = try #require(KeyboardShortcutSetting(event: keyDown("", keyCode: kVK_F5, modifiers: [.option])))
        #expect(function.display == "⌥F5")
    }

    @Test("A plain key, or one with Shift only, is not a global shortcut")
    func rejectsPlainKeys() throws {
        #expect(try KeyboardShortcutSetting(event: keyDown("n", keyCode: kVK_ANSI_N, modifiers: [])) == nil)
        #expect(try KeyboardShortcutSetting(event: keyDown("N", keyCode: kVK_ANSI_N, modifiers: [.shift])) == nil)
    }

    @Test("A saved shortcut survives being stored and read back")
    func codableRoundTrip() throws {
        let shortcut = KeyboardShortcutSetting(keyCode: UInt16(kVK_ANSI_N), modifiers: [.command, .option], key: "N")
        let data = try JSONEncoder().encode(shortcut)
        #expect(try JSONDecoder().decode(KeyboardShortcutSetting.self, from: data) == shortcut)
    }
}
