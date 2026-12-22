import Foundation
import IOBluetooth

/// Reports every time a paired WH-1000XM6 connects to this Mac, for example when the
/// headphones are turned on, so the app can pick them up by itself the way macOS picks
/// up AirPods.
///
/// IOBluetooth announces every Bluetooth device that connects, and not always on the
/// main thread: connections it learns about through Core Bluetooth, which other devices
/// can make, arrive on a queue of its own. So the announcement is handled on whatever
/// thread it arrives, and only the headphones' address and name go on to the main actor.
@MainActor
final class HeadphonesWatcher: NSObject {
    private let onConnect: (PairedDeviceInfo) -> Void
    private var registration: IOBluetoothUserNotification?

    /// `onConnect` runs on the main actor. Nothing is reported before `start()`.
    init(onConnect: @escaping (PairedDeviceInfo) -> Void) {
        self.onConnect = onConnect
        super.init()
    }

    func start() {
        guard registration == nil else { return }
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

    /// Nonisolated, because IOBluetooth calls it from its own queue for some devices. As
    /// a main-actor method it checked the thread on entry and stopped the app there.
    @objc private nonisolated func deviceConnected(_: IOBluetoothUserNotification, fromDevice device: IOBluetoothDevice) {
        guard let info = RFCOMMConnection.info(for: device), RFCOMMConnection.isLikelyXM6(info) else { return }
        Task { @MainActor [weak self] in
            self?.onConnect(info)
        }
    }
}
