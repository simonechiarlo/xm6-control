import Foundation
@testable import SonyHeadphonesKit
import Testing

/// Stands in for the `IOBluetoothDevice` that comes with a connection. The watcher asks
/// the device only for its address and name, and Objective-C looks those up by name, so
/// this is enough, and the tests never touch Bluetooth.
final class StandInBluetoothDevice: NSObject, Sendable {
    @objc let addressString: String?
    @objc let name: String?
    @objc var nameOrAddress: String? {
        name ?? addressString
    }

    init(address: String, name: String) {
        addressString = address
        self.name = name
    }
}

/// Where IOBluetooth announces a connection from.
enum AnnouncingThread: String, CaseIterable, Sendable {
    /// The main thread, as for the headphones.
    case main
    /// A queue of IOBluetooth's own, as for connections it learns about through Core
    /// Bluetooth, which other Bluetooth devices can make (seen on macOS 26).
    case ioBluetoothQueue
}

/// What the watcher reported, and whether each report came on the main thread.
@MainActor
final class WatcherReports {
    var devices: [PairedDeviceInfo] = []
    var onMainThread: [Bool] = []
}

@MainActor
@Suite("Watching for the headphones to connect")
struct HeadphonesWatcherTests {
    let headphones = StandInBluetoothDevice(address: "58-18-62-00-00-01", name: "WH-1000XM6")
    let mouse = StandInBluetoothDevice(address: "ac-49-db-00-00-02", name: "Magic Mouse")
    let reports = WatcherReports()
    let watcher: HeadphonesWatcher

    init() {
        let reports = reports
        // Not started: the tests announce connections themselves.
        watcher = HeadphonesWatcher { device in
            reports.devices.append(device)
            reports.onMainThread.append(Thread.isMainThread)
        }
    }

    /// Announces a connection the way IOBluetooth does: the Objective-C message
    /// `deviceConnected:fromDevice:`, sent from `thread`.
    func announce(_ device: StandInBluetoothDevice, from thread: AnnouncingThread) async {
        let watcher = watcher
        switch thread {
        case .main:
            _ = watcher.perform(NSSelectorFromString("deviceConnected:fromDevice:"), with: NSObject(), with: device)
        case .ioBluetoothQueue:
            await withCheckedContinuation { continuation in
                DispatchQueue(label: "IOBluetooth stand-in").async {
                    _ = watcher.perform(NSSelectorFromString("deviceConnected:fromDevice:"), with: NSObject(), with: device)
                    continuation.resume()
                }
            }
        }
    }

    @Test("Headphones that connect are reported on the main thread, whichever thread announces them",
          arguments: AnnouncingThread.allCases)
    func reportsHeadphones(from thread: AnnouncingThread) async {
        await announce(headphones, from: thread)
        await wait { !reports.devices.isEmpty }
        #expect(reports.devices == [PairedDeviceInfo(id: "58-18-62-00-00-01", name: "WH-1000XM6")])
        #expect(reports.onMainThread == [true])
    }

    @Test("Other Bluetooth devices that connect are ignored", arguments: AnnouncingThread.allCases)
    func ignoresOtherDevices(from thread: AnnouncingThread) async {
        await announce(mouse, from: thread)
        await announce(headphones, from: thread)
        // A report for the mouse would be queued on the main actor before the headphones'.
        await wait { !reports.devices.isEmpty }
        #expect(reports.devices.map(\.name) == ["WH-1000XM6"])
    }
}
