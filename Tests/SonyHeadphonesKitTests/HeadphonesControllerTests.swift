@testable import SonyHeadphonesKit
import Testing

@MainActor
@Suite("HeadphonesController with simulated headphones")
struct HeadphonesControllerTests {
    let headphones = SimulatedHeadphones()
    let controller: HeadphonesController
    let device = PairedDeviceInfo(id: "AA:BB:CC:DD:EE:FF", name: "WH-1000XM6")

    init() {
        controller = HeadphonesController(transport: headphones)
    }

    /// Lets the controller take in what the headphones just sent: it handles each event
    /// in a task of its own on the main actor.
    func settle() async {
        for _ in 0..<10 {
            await Task.yield()
        }
    }

    /// Connects and completes the handshake, as a protocol v2 headset does.
    func connectAndHandshake() async {
        controller.connect(toAddress: device.id, name: device.name)
        headphones.openChannel()
        await settle()
        headphones.acknowledgeLastCommand()
        headphones.send("01 00 00 00 00 00 00 00")
        await settle()
    }

    /// Waits until `condition` holds, checking every 50 ms, for at most `timeout`.
    func wait(upTo timeout: Duration = .seconds(3), until condition: () -> Bool) async {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !condition(), clock.now < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    /// Acknowledges each command as it arrives, until the controller has nothing left.
    func acknowledgeAll() async {
        var sent = -1
        while headphones.commands.count != sent {
            sent = headphones.commands.count
            headphones.acknowledgeLastCommand()
            await settle()
        }
    }

    @Test("Connecting sends the init command, and the init reply completes the handshake")
    func handshake() async {
        controller.connect(toAddress: device.id, name: device.name)
        #expect(headphones.connectRequests == [device.id])
        #expect(controller.connectionState == .connecting)

        headphones.openChannel()
        await settle()
        #expect(controller.connectionState == .initializing)
        #expect(headphones.commands == [SonyMessage(type: .command1, sequenceNumber: 0, payload: bytes("00 00"))])

        headphones.acknowledgeLastCommand()
        headphones.send("01 00 00 00 00 00 00 00")
        await settle()
        #expect(controller.connectionState == .connected)
        #expect(controller.protocolVersion == .v2)
        // The init reply had sequence number 0, so its ACK carries 1.
        #expect(headphones.acks.map(\.sequenceNumber) == [1])
    }

    @Test("After the handshake every setting is requested, one command at a time")
    func requestsEverySettingInTurn() async {
        await connectAndHandshake()
        // Only the first request is out; the others wait for its ACK.
        #expect(headphones.commands.map { Hex.string($0.payload) } == ["00 00", "66 15"])

        await acknowledgeAll()
        #expect(headphones.commands.dropFirst().map { Hex.string($0.payload) } == [
            "66 15", "66 17", "22 00", "f6 0c", "fa 0c", "26 05", "f6 01", "56 04", "56 00", "e6 09", "e6 04", "36 02",
        ])
        // The device list lives on the second message table.
        #expect(headphones.commands.last?.type == .command2)
    }

    @Test("Each ACK hands its sequence number to the next command")
    func sequenceNumbersAlternate() async {
        await connectAndHandshake()
        await acknowledgeAll()
        let numbers = headphones.commands.map(\.sequenceNumber)
        #expect(numbers == (0..<numbers.count).map { UInt8($0 % 2) })
    }

    @Test("A repeated ACK doesn't release another command")
    func repeatedAckIsIgnored() async throws {
        await connectAndHandshake()
        let current = try #require(headphones.commands.last)
        // The ACK that released this command carried its sequence number; sending it
        // again must not count as an ACK for this one.
        headphones.sendFrame(SonyMessage(type: .ack, sequenceNumber: current.sequenceNumber, payload: []))
        await settle()
        #expect(headphones.commands.last == current)
    }

    @Test("Replies and notifications update the state, and each one is acknowledged")
    func notificationsUpdateState() async {
        await connectAndHandshake()
        let acksBefore = headphones.acks.count
        headphones.send("25 00 48 01")
        headphones.send("69 19 01 01 01 00 0a 00 00")
        headphones.send("59 04 a0 0a 0b 0a 09 07 06 06 06 06 06 06")
        await settle()
        #expect(controller.battery == BatteryStatus(level: 72, isCharging: true))
        #expect(controller.ambientSound == AmbientSoundState(mode: .ambientSound, level: 10, subtype: 0x17))
        #expect(controller.equalizer?.bands == [5, 4, 3, 1, 0, 0, 0, 0, 0, 0])
        #expect(headphones.acks.count == acksBefore + 3)
    }

    @Test("With the connect adjustment on, a first report of Off becomes Noise Canceling at level 15")
    func connectAdjustment() async {
        controller.appliesConnectDefaults = true
        await connectAndHandshake()
        headphones.send("67 15 01 00 00 00 00")
        await settle()
        #expect(controller.ambientSound == AmbientSoundState(mode: .noiseCancelling, level: 15, subtype: 0x15))

        await acknowledgeAll()
        #expect(headphones.commands.last?.payload == bytes("68 15 01 01 00 00 0f"))

        // A later report, such as a change made on the headphones, is shown as it is.
        headphones.send("69 19 01 00 00 00 00 00 00")
        await settle()
        #expect(controller.ambientSound?.mode == .off)
    }

    @Test("Without the connect adjustment, the first report is shown as it is")
    func noConnectAdjustment() async {
        await connectAndHandshake()
        headphones.send("67 15 01 00 00 00 00")
        await settle()
        #expect(controller.ambientSound?.mode == .off)
        await acknowledgeAll()
        #expect(!headphones.commands.contains { $0.payload.first == 0x68 })
    }

    @Test("Dragging an equalizer band sends only the last curve")
    func equalizerWritesCoalesce() async throws {
        await connectAndHandshake()
        await acknowledgeAll()
        let before = headphones.commands.count
        controller.setEqualizerBands([1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        controller.setEqualizerBands([2, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        controller.setEqualizerBands([3, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        await wait { headphones.commands.count > before }
        // Time for any other write to be queued, then let every queued command out.
        try await Task.sleep(for: .milliseconds(300))
        await acknowledgeAll()
        #expect(headphones.commands.dropFirst(before).map(\.payload) == [bytes("58 04 a0 0a 09 06 06 06 06 06 06 06 06 06")])
    }

    @Test("A closed channel means disconnected, and a failure keeps its message")
    func closedAndFailed() async {
        await connectAndHandshake()
        headphones.closeChannel()
        await settle()
        #expect(controller.connectionState == .disconnected)

        headphones.fail("Something broke")
        await settle()
        #expect(controller.connectionState == .failed("Something broke"))
        #expect(controller.lastError == "Something broke")
    }

    @Test("Switching noise control goes Noise Canceling, Ambient Sound, Off, and back")
    func cyclesNoiseControl() async {
        await connectAndHandshake()
        await acknowledgeAll()
        headphones.send("67 15 01 01 00 00 0f")
        await settle()
        #expect(controller.cycleNoiseControl() == .ambientSound)
        #expect(controller.cycleNoiseControl() == .off)
        #expect(controller.cycleNoiseControl() == .noiseCancelling)
        await acknowledgeAll()
        #expect(headphones.commands.suffix(3).map { Hex.string($0.payload) } == [
            "68 15 01 01 01 00 0f", "68 15 01 00 00 00 0f", "68 15 01 01 00 00 0f",
        ])
    }

    @Test("Switching noise control does nothing while disconnected")
    func cycleNeedsConnection() {
        #expect(controller.cycleNoiseControl() == nil)
        #expect(headphones.received.isEmpty)
    }

    @Test("In the demo nothing is sent to the headphones")
    func demoSendsNothing() {
        controller.loadDemoState()
        controller.setAmbientSound(AmbientSoundState(mode: .ambientSound, level: 10))
        controller.setListeningMode(.cinema)
        #expect(headphones.received.isEmpty)
        #expect(controller.ambientSound?.mode == .ambientSound)
        #expect(controller.listeningMode == .cinema)
    }

    // MARK: - Automatic connection

    @Test("Automatic connection waits for an attempt already under way, and tries again if it fails")
    func automaticConnectionWaitsForAttempt() async throws {
        controller.connect(toAddress: device.id, name: device.name)
        controller.headphonesConnectedToMac(device, after: .zero)
        try await Task.sleep(for: .milliseconds(300))
        #expect(headphones.connectRequests.count == 1)

        headphones.fail("Not ready yet")
        await wait { headphones.connectRequests.count == 2 }
        #expect(headphones.connectRequests.count == 2)
    }

    @Test("Automatic connection leaves a running session alone")
    func automaticConnectionLeavesSessionAlone() async throws {
        await connectAndHandshake()
        controller.headphonesConnectedToMac(device, after: .zero)
        try await Task.sleep(for: .milliseconds(300))
        #expect(headphones.connectRequests.count == 1)
        #expect(controller.connectionState == .connected)
    }

    @Test("Disconnecting cancels a pending automatic connection")
    func disconnectCancelsAutomaticConnection() async throws {
        controller.headphonesConnectedToMac(device, after: .milliseconds(300))
        controller.disconnect()
        try await Task.sleep(for: .milliseconds(600))
        #expect(headphones.connectRequests.isEmpty)
    }

    @Test("Automatic connection connects headphones that just appeared")
    func automaticConnectionConnects() async {
        controller.headphonesConnectedToMac(device, after: .zero)
        await wait { !headphones.connectRequests.isEmpty }
        #expect(headphones.connectRequests == [device.id])
        #expect(controller.connectionState == .connecting)
    }
}
