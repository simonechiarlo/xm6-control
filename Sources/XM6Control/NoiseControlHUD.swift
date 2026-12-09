import AppKit
import SonyHeadphonesKit
import SwiftUI

/// The small panel that briefly shows what the keyboard shortcut did, like the volume
/// and brightness indicators macOS shows near the top of the screen.
@MainActor
enum NoiseControlHUD {
    private static var panel: NSPanel?
    private static var hideTask: Task<Void, Never>?

    static func show(_ mode: AmbientSoundMode) {
        switch mode {
        case .noiseCancelling: show("Noise Canceling", symbol: "person.wave.2.fill")
        case .ambientSound: show("Ambient Sound", symbol: "waveform.and.person.filled")
        case .off: show("Off", symbol: "xmark")
        }
    }

    static func showNotConnected() {
        show("Headphones not connected", symbol: "headphones")
    }

    private static func show(_ title: LocalizedStringResource, symbol: String) {
        let panel = panel ?? makePanel()
        self.panel = panel
        let content = NSHostingView(rootView: HUDContent(title: title, symbol: symbol))
        let size = content.fittingSize
        panel.contentView = content
        panel.setContentSize(size)
        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 16))
        }
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }
            guard !Task.isCancelled else { return }
            panel.orderOut(nil)
        }
    }

    /// Floats above other windows on every Space, never takes the focus and lets
    /// clicks through.
    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        return panel
    }
}

private struct HUDContent: View {
    let title: LocalizedStringResource
    let symbol: String

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
        }
        .font(.title3.weight(.semibold))
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: .capsule)
        .padding(8)
    }
}
