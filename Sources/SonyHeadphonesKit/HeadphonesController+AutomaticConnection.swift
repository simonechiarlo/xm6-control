import Foundation

// Picking the headphones up by themselves when they connect to the Mac, the way
// macOS picks up AirPods.

public extension HeadphonesController {
    /// Connects by itself whenever the headphones connect to this Mac, for example when
    /// they're turned on, the way macOS picks up AirPods; right away if they already are.
    /// Off until called, so demo mode and the probe tools never connect on their own.
    func connectAutomatically() {
        guard !isDemo, watcher == nil else { return }
        let watcher = HeadphonesWatcher { [weak self] device in
            self?.headphonesConnectedToMac(device, after: .seconds(2))
        }
        watcher.start()
        self.watcher = watcher
        if let device = RFCOMMConnection.connectedXM6() {
            headphonesConnectedToMac(device, after: .zero)
        }
    }
}

extension HeadphonesController {
    /// Starts a session with headphones that just connected to the Mac, unless one is
    /// already running. The delay lets a headset that was just turned on finish bringing
    /// up its audio first, which is when it answers on the control channel.
    func headphonesConnectedToMac(_ device: PairedDeviceInfo, after delay: Duration) {
        automaticConnectTask?.cancel()
        automaticConnectTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            // An attempt already under way finishes first: it may have started before
            // the headphones were on, and then fail, which calls for a fresh one.
            for _ in 0..<30 {
                guard let self, !Task.isCancelled else { return }
                switch connectionState {
                case .disconnected, .failed:
                    connect(toAddress: device.id, name: device.name)
                    return
                case .connected:
                    return
                case .searching, .connecting, .initializing:
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }
}
