import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Records a keyboard shortcut: click, then type the combination. Escape cancels.
struct ShortcutRecorder: View {
    @Binding var shortcut: KeyboardShortcutSetting?
    @State private var isRecording = false
    @State private var monitor = KeyMonitor()

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Group {
                    if isRecording {
                        Text("Type the Shortcut")
                    } else if let shortcut {
                        Text(verbatim: shortcut.display)
                    } else {
                        Text("Record Shortcut")
                    }
                }
                .frame(minWidth: 120)
            }
            if shortcut != nil, !isRecording {
                Button {
                    shortcut = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .help("Remove Shortcut")
                .accessibilityLabel("Remove Shortcut")
            }
        }
        .onDisappear(perform: stopRecording)
    }

    private func startRecording() {
        isRecording = true
        // The current shortcut would otherwise fire instead of being recorded again.
        GlobalShortcut.shared.suspend()
        monitor.start { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
            } else if let recorded = KeyboardShortcutSetting(event: event) {
                shortcut = recorded
                stopRecording()
            } else {
                NSSound.beep()
            }
        }
    }

    private func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        monitor.stop()
        GlobalShortcut.shared.resume()
    }
}

/// Watches the keys typed in this app while recording, and swallows them.
@MainActor
private final class KeyMonitor {
    private var token: Any?

    func start(_ handle: @escaping (NSEvent) -> Void) {
        stop()
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { handle(event) }
            return nil
        }
    }

    func stop() {
        if let token {
            NSEvent.removeMonitor(token)
        }
        token = nil
    }
}
