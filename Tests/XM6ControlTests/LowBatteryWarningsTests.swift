import SonyHeadphonesKit
import Testing
@testable import XM6Control

@Suite("When to warn about a low battery")
struct LowBatteryWarningsTests {
    func readings(_ levels: [Int], charging: Bool = false) -> [BatteryStatus] {
        levels.map { BatteryStatus(level: $0, isCharging: charging) }
    }

    @Test("A draining battery warns once at 20% and once at 10%")
    func warnsAtEachThresholdOnce() {
        var warnings = LowBatteryWarnings()
        let warned = readings([80, 21, 20, 19, 15, 11, 10, 9, 3]).map { warnings.warning(for: $0) }
        #expect(warned == [nil, nil, 20, nil, nil, nil, 10, nil, nil])
    }

    @Test("A battery already at 8% when the headphones connect warns once, for 10%")
    func warnsOnceWhenAlreadyLow() {
        var warnings = LowBatteryWarnings()
        #expect(readings([8, 7]).map { warnings.warning(for: $0) } == [10, nil])
    }

    @Test("Charging starts the warnings over")
    func chargingResets() {
        var warnings = LowBatteryWarnings()
        #expect(warnings.warning(for: BatteryStatus(level: 18, isCharging: false)) == 20)
        #expect(warnings.warning(for: BatteryStatus(level: 18, isCharging: true)) == nil)
        #expect(warnings.warning(for: BatteryStatus(level: 18, isCharging: false)) == 20)
    }

    @Test("A reading above 25% after charging elsewhere starts the warnings over")
    func highReadingResets() {
        var warnings = LowBatteryWarnings()
        #expect(warnings.warning(for: BatteryStatus(level: 20, isCharging: false)) == 20)
        #expect(warnings.warning(for: BatteryStatus(level: 90, isCharging: false)) == nil)
        #expect(warnings.warning(for: BatteryStatus(level: 20, isCharging: false)) == 20)
    }

    @Test("No warning while charging, however low")
    func noWarningWhileCharging() {
        var warnings = LowBatteryWarnings()
        #expect(readings([15, 5], charging: true).map { warnings.warning(for: $0) } == [nil, nil])
    }
}
