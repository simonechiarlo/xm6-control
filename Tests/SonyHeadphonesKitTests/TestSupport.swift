@testable import SonyHeadphonesKit
import Testing

/// Parses space-separated hex such as `"58 04 a0"`, so byte sequences in the tests read
/// the same as in the protocol log and in the code comments they were taken from.
func bytes(_ hex: String, sourceLocation: SourceLocation = #_sourceLocation) -> [UInt8] {
    hex.split(separator: " ").map { token in
        guard let byte = UInt8(token, radix: 16) else {
            Issue.record("Not a hex byte: \(token)", sourceLocation: sourceLocation)
            return 0
        }
        return byte
    }
}

/// Decodes a payload with the same dispatcher the controller uses for incoming messages.
func event(
    _ hex: String,
    on messageType: SonyMessageType = .command1,
    sourceLocation: SourceLocation = #_sourceLocation
) -> HeadphonesEvent? {
    SonyEventDecoder.decode(payload: bytes(hex, sourceLocation: sourceLocation), messageType: messageType)
}

/// Waits until `condition` holds, checking every 50 ms, for at most `timeout`.
@MainActor
func wait(upTo timeout: Duration = .seconds(3), until condition: () -> Bool) async {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while !condition(), clock.now < deadline {
        try? await Task.sleep(for: .milliseconds(50))
    }
}
