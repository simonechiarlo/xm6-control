import Foundation
import IOBluetooth

public enum RFCOMMConnectionEvent: Sendable {
    case opened
    case closed
    case dataReceived([UInt8])
    case failed(String)
}

/// A short description of a paired classic-Bluetooth device, for UI display / manual
/// device selection. Deliberately doesn't carry the `IOBluetoothDevice` itself so it can
/// cross to SwiftUI without any Objective-C bridging concerns.
public struct PairedDeviceInfo: Identifiable, Equatable, Sendable {
    public let id: String // Bluetooth address string
    public let name: String
}

/// Opens and manages a classic-Bluetooth RFCOMM channel to a paired Sony headset,
/// using the same UUID-based SDP discovery Gadgetbridge uses (see `SonyHeadphonesSupport.java`):
/// look up the vendor service UUID on the already-paired device, read back the RFCOMM
/// channel ID from the SDP record, then open that channel directly. There is no fixed
/// channel number -- it's assigned by the headset and must be discovered per-connection.
///
/// Main thread only: IOBluetooth delivers its callbacks on the run loop of the thread
/// that started the connection, and every call into this class hops to the main queue.
@MainActor
public final class RFCOMMConnection: NSObject {
    public static let serviceUUIDv1 = "96CC203E-5068-46AD-B32D-E316F5E069BA"
    public static let serviceUUIDv2 = "956C7B26-D49A-4BA8-B03F-B17D393CB6E2"

    public var onEvent: ((RFCOMMConnectionEvent) -> Void)?

    private var device: IOBluetoothDevice?
    private var channel: IOBluetoothRFCOMMChannel?
    /// Guards the one-shot retry when a channel open fails outright.
    private var didRetryChannelOpen = false

    override public init() {
        super.init()
    }

    // MARK: - Discovery

    public static func pairedDevices() -> [PairedDeviceInfo] {
        (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).compactMap(info(for:))
    }

    public static func findLikelyXM6() -> PairedDeviceInfo? {
        pairedDevices().first(where: isLikelyXM6)
    }

    /// The paired WH-1000XM6 that is connected to this Mac right now, if any.
    static func connectedXM6() -> PairedDeviceInfo? {
        (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? [])
            .filter { $0.isConnected() }
            .compactMap(info(for:))
            .first(where: isLikelyXM6)
    }

    /// Recognizes the headphones by name, the way they appear in Bluetooth settings,
    /// including a name the person has added to, such as "Simone's WH-1000XM6".
    nonisolated static func isLikelyXM6(_ device: PairedDeviceInfo) -> Bool {
        device.name.localizedCaseInsensitiveContains("WH-1000XM6")
    }

    /// Any thread: HeadphonesWatcher calls it on the thread IOBluetooth announces a
    /// connection on, to read the device where it was handed over.
    nonisolated static func info(for device: IOBluetoothDevice) -> PairedDeviceInfo? {
        guard let address = device.addressString else { return nil }
        return PairedDeviceInfo(id: address, name: device.name ?? device.nameOrAddress ?? address)
    }

    private static func device(forAddress address: String) -> IOBluetoothDevice? {
        // Prefer the registry's own object for this address: it carries the paired-device
        // state, where a freshly constructed one starts blank.
        if let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice],
           let match = paired.first(where: { $0.addressString?.caseInsensitiveCompare(address) == .orderedSame }) {
            return match
        }
        return IOBluetoothDevice(addressString: address)
    }

    // MARK: - Connect

    public func connect(toDeviceAddress address: String) {
        DispatchQueue.main.async { [self] in
            guard let device = Self.device(forAddress: address) else {
                onEvent?(.failed(String(localized: "Could not resolve Bluetooth address \(address)", bundle: .module)))
                return
            }
            self.device = device
            didRetryChannelOpen = false

            if device.isConnected() {
                beginServiceDiscovery(on: device)
            } else {
                let result = device.openConnection(self)
                if result != kIOReturnSuccess {
                    onEvent?(.failed(String(localized: "Failed to open Bluetooth connection (code \(result))", bundle: .module)))
                }
                // else: wait for connectionComplete(_:status:) delegate callback
            }
        }
    }

    public func disconnect() {
        DispatchQueue.main.async { [self] in
            // Detach before closing: `close()` is asynchronous, and a channel still tearing
            // down would otherwise fire `rfcommChannelClosed` after the next connect has
            // begun, knocking the fresh session straight back to "disconnected".
            channel?.setDelegate(nil)
            _ = channel?.close()
            channel = nil
            device = nil
        }
    }

    public func write(_ bytes: [UInt8]) {
        DispatchQueue.main.async { [self] in
            guard let channel else {
                onEvent?(.failed(String(localized: "Tried to write with no open channel", bundle: .module)))
                return
            }
            var mutableBytes = bytes
            let result = mutableBytes.withUnsafeMutableBytes { rawBuffer -> IOReturn in
                guard let base = rawBuffer.baseAddress else { return kIOReturnBadArgument }
                return channel.writeSync(base, length: UInt16(rawBuffer.count))
            }
            if result != kIOReturnSuccess {
                onEvent?(.failed(String(localized: "Write failed (code \(result))", bundle: .module)))
            }
        }
    }

    // MARK: - Service discovery

    private func beginServiceDiscovery(on device: IOBluetoothDevice) {
        // Prefer a cached SDP record from prior pairing (fast path); fall back to a
        // live SDP query if the vendor service hasn't been cached yet.
        if let record = serviceRecord(on: device, uuidString: Self.serviceUUIDv2)
            ?? serviceRecord(on: device, uuidString: Self.serviceUUIDv1) {
            openChannel(device: device, record: record)
            return
        }

        // Deliberately the unfiltered query: the `uuids:` overload reports success and
        // then never calls `sdpQueryComplete`, so a connection that has to fall back to
        // live discovery hangs forever instead of failing.
        let result = device.performSDPQuery(self)
        if result != kIOReturnSuccess {
            onEvent?(.failed(String(localized: "SDP query failed to start (code \(result))", bundle: .module)))
        }
    }

    private func serviceRecord(on device: IOBluetoothDevice, uuidString: String) -> IOBluetoothSDPServiceRecord? {
        guard let uuid = Self.sdpUUID(uuidString) else { return nil }
        return device.getServiceRecord(for: uuid)
    }

    private func openChannel(device: IOBluetoothDevice, record: IOBluetoothSDPServiceRecord) {
        var channelID: BluetoothRFCOMMChannelID = 0
        let status = record.getRFCOMMChannelID(&channelID)
        guard status == kIOReturnSuccess else {
            onEvent?(.failed(String(
                localized: "Sony control service not found. Make sure the headphones are connected as an audio device first, then try again.",
                bundle: .module
            )))
            return
        }

        var newChannel: IOBluetoothRFCOMMChannel?
        let openStatus = device.openRFCOMMChannelAsync(&newChannel, withChannelID: channelID, delegate: self)
        if openStatus != kIOReturnSuccess {
            // The headset serves one control channel at a time; just after a reconnect the
            // previous one can still be tearing down. Worth one more try before giving up.
            guard !didRetryChannelOpen else {
                onEvent?(.failed(String(localized: "Failed to open RFCOMM channel (code \(openStatus))", bundle: .module)))
                return
            }
            didRetryChannelOpen = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self, self.device === device else { return }
                openChannel(device: device, record: record)
            }
            return
        }
        channel = newChannel
    }

    private static func sdpUUID(_ uuidString: String) -> IOBluetoothSDPUUID? {
        guard let uuid = UUID(uuidString: uuidString) else { return nil }
        var bytes = uuid.uuid
        return withUnsafeBytes(of: &bytes) { raw in
            IOBluetoothSDPUUID(bytes: raw.baseAddress, length: raw.count)
        }
    }
}

// MARK: - IOBluetoothDevice async callbacks (informal delegate, matched by selector)

extension RFCOMMConnection {
    @objc func connectionComplete(_ device: IOBluetoothDevice!, status: IOReturn) {
        // Callbacks for a device we've moved on from belong to an abandoned attempt.
        guard let device, device === self.device else { return }
        guard status == kIOReturnSuccess else {
            onEvent?(.failed(String(localized: "Failed to connect to headphones (code \(status))", bundle: .module)))
            return
        }
        beginServiceDiscovery(on: device)
    }

    @objc func sdpQueryComplete(_ device: IOBluetoothDevice!, status: IOReturn) {
        guard let device, device === self.device else { return }
        guard status == kIOReturnSuccess else {
            onEvent?(.failed(String(
                localized: "Service discovery failed (code \(status)). Make sure the headphones are connected as an audio device first.",
                bundle: .module
            )))
            return
        }
        if let record = serviceRecord(on: device, uuidString: Self.serviceUUIDv2)
            ?? serviceRecord(on: device, uuidString: Self.serviceUUIDv1) {
            openChannel(device: device, record: record)
        } else if (device.services as? [IOBluetoothSDPServiceRecord])?.isEmpty ?? true {
            // Discovery "succeeded" but returned no services at all -- not even the audio
            // profiles the headset is demonstrably using. That is what a missing Bluetooth
            // privilege looks like from in here: the calls are accepted and quietly dropped.
            let problem = String(localized: "macOS reported no Bluetooth services for these headphones.", bundle: .module)
            let fix = String(
                localized: "Check that XM6 Control is enabled under System Settings \u{2192} Privacy & Security \u{2192} Bluetooth.",
                bundle: .module
            )
            onEvent?(.failed("\(problem) \(fix)"))
        } else {
            onEvent?(.failed(String(localized: "Couldn't find the Sony control service on this device.", bundle: .module)))
        }
    }
}

// MARK: - IOBluetoothRFCOMMChannelDelegate

/// IOBluetooth predates Swift concurrency and doesn't say which thread calls the
/// delegate. It's the main thread here, and @preconcurrency checks that at run time.
extension RFCOMMConnection: @preconcurrency IOBluetoothRFCOMMChannelDelegate {
    public func rfcommChannelOpenComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!, status error: IOReturn) {
        guard rfcommChannel === channel else { return } // stale channel from an old attempt
        guard error == kIOReturnSuccess else {
            onEvent?(.failed(String(localized: "RFCOMM channel failed to open (code \(error))", bundle: .module)))
            return
        }
        // Opening the ACL/RFCOMM link too fast after pairing/wake can cause the very
        // first write to be silently dropped by the headset; give it a moment.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.onEvent?(.opened)
        }
    }

    public func rfcommChannelData(_ rfcommChannel: IOBluetoothRFCOMMChannel!, data dataPointer: UnsafeMutableRawPointer!, length dataLength: Int) {
        guard let dataPointer, rfcommChannel === channel else { return }
        let bytes = Array(UnsafeRawBufferPointer(start: dataPointer, count: dataLength))
        onEvent?(.dataReceived(bytes))
    }

    public func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        guard rfcommChannel === channel else { return } // stale channel from an old attempt
        channel = nil
        onEvent?(.closed)
    }
}
