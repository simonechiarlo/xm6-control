import Foundation
import IOBluetooth

/// Reports every time a paired WH-1000XM6 connects to this Mac, for example when the
/// headphones are turned on, so the app can pick them up by itself the way macOS picks
/// up AirPods.
///
/// Main thread only, like RFCOMMConnection: macOS delivers the notification on the run
/// loop of the thread that registered for it.
@MainActor
final class HeadphonesWatcher: NSObject {
    private let onConnect: (PairedDeviceInfo) -> Void
    private var registration: IOBluetoothUserNotification?

    init(onConnect: @escaping (PairedDeviceInfo) -> Void) {
        self.onConnect = onConnect
        super.init()
        registration = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(deviceConnected(_:fromDevice:))
        )
    }

    /// Stops listening. The watcher is otherwise kept for the life of the app.
    func stop() {
        registration?.unregister()
        registration = nil
    }

    @objc private func deviceConnected(_: IOBluetoothUserNotification, fromDevice device: IOBluetoothDevice) {
        guard let info = RFCOMMConnection.info(for: device), RFCOMMConnection.isLikelyXM6(info) else { return }
        onConnect(info)
    }
}
