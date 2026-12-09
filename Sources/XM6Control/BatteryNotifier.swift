import Combine
import Foundation
import SonyHeadphonesKit
import UserNotifications

/// Decides when to warn about a low battery: once when it reaches 20% and once at
/// 10%, the way macOS warns about AirPods, and again only after the headphones have
/// been charged.
struct LowBatteryWarnings {
    static let thresholds = [20, 10]
    /// Above this the warnings start over, for a reading that arrives after the
    /// headphones were charged somewhere else.
    static let resetLevel = 25

    private var warned: Set<Int> = []

    /// The threshold to warn about for this reading, if any.
    mutating func warning(for status: BatteryStatus) -> Int? {
        if status.isCharging || status.level > Self.resetLevel {
            warned.removeAll()
            return nil
        }
        // Reaching 10% straight away is one warning, not two.
        guard let threshold = Self.thresholds.filter({ status.level <= $0 && !warned.contains($0) }).min() else {
            return nil
        }
        warned.formUnion(Self.thresholds.filter { $0 >= threshold })
        return threshold
    }
}

/// Shows a notification when the headphones' battery runs low, if the person wants it.
@MainActor
final class BatteryNotifier {
    private var warnings = LowBatteryWarnings()
    private var subscriptions: Set<AnyCancellable> = []

    init(controller: HeadphonesController, settings: AppSettings) {
        controller.$battery
            .compactMap(\.self)
            .sink { [weak self, weak settings] status in
                // Kept up to date even while warnings are off, so turning them on
                // doesn't announce a level reached long ago.
                guard let self, warnings.warning(for: status) != nil, settings?.warnsWhenBatteryLow == true else { return }
                post(level: status.level)
            }
            .store(in: &subscriptions)

        settings.$warnsWhenBatteryLow
            .filter(\.self)
            .sink { _ in Self.requestPermission() }
            .store(in: &subscriptions)
    }

    /// Asks once whether the app may show notifications; macOS remembers the answer.
    private static func requestPermission() {
        Task {
            let center = UNUserNotificationCenter.current()
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
        }
    }

    private func post(level: Int) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Headphones battery low")
        content.body = String(localized: "Your WH-1000XM6 are at \(level)%. Charge them soon.")
        content.sound = .default
        // One identifier, so the 10% warning replaces the 20% one.
        let request = UNNotificationRequest(identifier: "low-battery", content: content, trigger: nil)
        Task {
            try? await UNUserNotificationCenter.current().add(request)
        }
    }
}
