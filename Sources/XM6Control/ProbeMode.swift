#if DEBUG
import AppKit
import Foundation
import SonyHeadphonesKit

/// Hidden developer mode: `open "XM6 Control.app" --args --probe "f6 05" "26 05"`
/// connects, sends each raw hex payload ~1.5s apart, records every inbound message
/// to `~/Library/Application Support/XM6 Control/probe.log`, then quits.
/// Prefix a payload with "t2:" to send it on the second message table (0x0e).
/// Runs inside the app (not a bare CLI) so the Bluetooth privacy grant applies.
/// Debug builds only (`./Scripts/build_app.sh Debug`): see the stub below.
@MainActor
enum ProbeMode {
    private(set) static var active = false
    private static var controller: HeadphonesController?

    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let flagIndex = args.firstIndex(of: "--probe") else { return }
        active = true

        let logURL = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("XM6 Control/probe.log")
        try? Data("=== probe \(Date()) ===\n".utf8).write(to: logURL)

        func emit(_ line: String) {
            if let handle = try? FileHandle(forWritingTo: logURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: Data((line + "\n").utf8))
            }
        }

        // Every argument has to be a valid payload: a typo stops the probe rather than
        // sending something else.
        let payloads = args[(flagIndex + 1)...].map { raw in
            guard let payload = Hex.payload(raw) else {
                emit("ERROR: not a hex payload: \"\(raw)\"")
                exit(1)
            }
            return payload
        }

        let probe = HeadphonesController()
        controller = probe
        probe.rawMessageHandler = { type, payload in
            emit("RX[\(type == .command2 ? "T2" : "T1")] \(Hex.string(payload))")
        }

        Task { @MainActor in
            probe.autoConnect()
            for _ in 0..<50 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                if probe.connectionState == .connected { break }
            }
            guard probe.connectionState == .connected else {
                emit("ERROR: could not connect (\(probe.connectionState))")
                exit(2)
            }
            emit("connected; draining initial queries...")
            try? await Task.sleep(nanoseconds: 3_000_000_000)

            for (type, payload) in payloads {
                emit("TX[\(type == .command2 ? "T2" : "T1")] \(Hex.string(payload))")
                probe.sendRaw(payload, type: type)
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }

            try? await Task.sleep(nanoseconds: 4_000_000_000)
            emit("done")
            probe.disconnect()
            exit(0)
        }
    }
}

#else

/// Release builds leave the probe out. It runs under the app's Bluetooth permission,
/// so in a shipped app any local process could launch it with `--probe` and send
/// arbitrary bytes to the headphones. This stub keeps the call sites unchanged.
@MainActor
enum ProbeMode {
    static let active = false
    static func runIfRequested() {}
}

#endif
