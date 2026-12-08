import Foundation

public struct BatteryStatus: Equatable, Sendable {
    /// 0...100. A report outside that range is clamped rather than shown as is.
    public var level: Int
    public var isCharging: Bool

    public init(level: Int, isCharging: Bool) {
        self.level = max(0, min(100, level))
        self.isCharging = isCharging
    }
}
