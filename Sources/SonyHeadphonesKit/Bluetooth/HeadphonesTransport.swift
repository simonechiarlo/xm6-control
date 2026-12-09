import Foundation

/// The link a HeadphonesController talks through: RFCOMMConnection in the app, and a
/// simulated pair of headphones in the tests.
@MainActor
protocol HeadphonesTransport: AnyObject {
    var onEvent: ((RFCOMMConnectionEvent) -> Void)? { get set }
    func connect(toDeviceAddress address: String)
    func disconnect()
    func write(_ bytes: [UInt8])
}

extension RFCOMMConnection: HeadphonesTransport {}
