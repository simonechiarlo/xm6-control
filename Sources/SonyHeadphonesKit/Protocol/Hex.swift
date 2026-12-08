import Foundation

/// Bytes as space-separated hex, such as "58 04 a0": the way the protocol log, the code
/// comments and the developer probes (XM6Probe and the app's Debug-only `--probe`)
/// write them.
public enum Hex {
    /// "58 04 a0" for [0x58, 0x04, 0xa0].
    public static func string(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02x", $0) }.joined(separator: " ")
    }

    /// [0x58, 0x04, 0xa0] for "58 04 a0". Nil unless every token is a hex byte and there
    /// is at least one, so a typo can't turn into a different payload.
    public static func bytes(_ text: some StringProtocol) -> [UInt8]? {
        let tokens = text.split(separator: " ")
        let bytes = tokens.compactMap { UInt8($0, radix: 16) }
        guard !bytes.isEmpty, bytes.count == tokens.count else { return nil }
        return bytes
    }

    /// A payload typed for the probes. "f6 05" goes on the first message table, and a
    /// "t2:" prefix, as in "t2:36 02", puts it on the second one (0x0e).
    public static func payload(_ text: String) -> (type: SonyMessageType, bytes: [UInt8])? {
        if text.hasPrefix("t2:") {
            return bytes(text.dropFirst(3)).map { (.command2, $0) }
        }
        return bytes(text).map { (.command1, $0) }
    }
}
