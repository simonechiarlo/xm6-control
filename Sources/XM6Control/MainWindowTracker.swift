import AppKit
import SwiftUI

/// Remembers the dashboard's window so "open the app" can mean "show the window that
/// is already there" rather than "make another one".
///
/// The dashboard is a `WindowGroup`, which creates a fresh window on every
/// `openWindow(id: "main")`. Every path that opens the dashboard goes through
/// `show(using:)`, so there is only ever one.
@MainActor
final class MainWindowTracker {
    static let shared = MainWindowTracker()

    /// Weak, so a window SwiftUI has released doesn't keep being offered back.
    weak var window: NSWindow?

    /// Brings the existing dashboard to the front, restoring it from the Dock if it
    /// was minimized. Returns false when there is no live dashboard window, so the
    /// caller can create one.
    @discardableResult
    func bringForward() -> Bool {
        guard let window, window.isVisible || window.isMiniaturized else { return false }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return true
    }

    /// Shows the dashboard: the existing window if there is one, a new one if not.
    func show(using openWindow: OpenWindowAction) {
        guard !bringForward() else { return }
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
