@testable import SonyHeadphonesKit
import Testing

/// A pair of headphones in software, in place of the Bluetooth link: it records every
/// frame the controller writes and sends frames back the way a WH-1000XM6 does.
@MainActor
final class SimulatedHeadphones: HeadphonesTransport {
    var onEvent: ((RFCOMMConnectionEvent) -> Void)?
    /// The addresses the controller asked to connect to, in order.
    private(set) var connectRequests: [String] = []
    /// Every frame the controller wrote, decoded, ACKs included.
    private(set) var received: [SonyMessage] = []
    private let parser = FrameParser()
    /// The sequence number of the headphones' own replies and notifications.
    private var ownSequence: UInt8 = 0

    func connect(toDeviceAddress address: String) {
        connectRequests.append(address)
    }

    func disconnect() {}

    func write(_ bytes: [UInt8]) {
        received += parser.feed(bytes)
    }

    /// The commands the controller sent, without its ACKs.
    var commands: [SonyMessage] {
        received.filter { $0.type != .ack }
    }

    /// The ACKs the controller sent for the headphones' messages.
    var acks: [SonyMessage] {
        received.filter { $0.type == .ack }
    }

    // MARK: - What the headphones do

    func openChannel() {
        onEvent?(.opened)
    }

    func closeChannel() {
        onEvent?(.closed)
    }

    func fail(_ message: String) {
        onEvent?(.failed(message))
    }

    /// Acknowledges the last command, as the headset does: with the complement of that
    /// command's sequence number, which the controller then uses for its next command.
    func acknowledgeLastCommand() {
        guard let last = commands.last else { return }
        sendFrame(SonyMessage(type: .ack, sequenceNumber: last.sequenceNumber ^ 1, payload: []))
    }

    /// Sends a reply or a notification on the first message table, or on the second.
    func send(_ hex: String, on type: SonyMessageType = .command1) {
        sendFrame(SonyMessage(type: type, sequenceNumber: ownSequence, payload: bytes(hex)))
        ownSequence ^= 1
    }

    func sendFrame(_ message: SonyMessage) {
        onEvent?(.dataReceived(message.encode()))
    }
}
