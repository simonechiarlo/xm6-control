import AppKit
import SwiftUI

/// Reports the window a view ends up in. A SwiftUI view has no direct handle on its
/// `NSWindow`; this zero-size AppKit view picks it up once it is attached.
struct WindowReader: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void

    func makeNSView(context _: Context) -> NSView {
        let view = NSView()
        report(from: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context _: Context) {
        report(from: nsView)
    }

    private func report(from view: NSView) {
        // The view isn't in a window yet when it is created; look on the next pass.
        DispatchQueue.main.async {
            if let window = view.window {
                onWindow(window)
            }
        }
    }
}
