import Foundation

public enum SpeakToChatSensitivity: UInt8, CaseIterable, Sendable, Identifiable {
    case auto = 0x00
    case high = 0x01
    case low = 0x02

    public var id: UInt8 { rawValue }

    public var label: String {
        switch self {
        case .auto: return String(localized: "Auto", bundle: .module)
        case .high: return String(localized: "High", bundle: .module)
        case .low: return String(localized: "Low", bundle: .module)
        }
    }
}

public enum SpeakToChatTimeout: UInt8, CaseIterable, Sendable, Identifiable {
    case short = 0x00
    case standard = 0x01
    case long = 0x02
    case off = 0x03

    public var id: UInt8 { rawValue }

    public var label: String {
        switch self {
        case .short: return String(localized: "Short", bundle: .module)
        case .standard: return String(localized: "Standard", bundle: .module)
        case .long: return String(localized: "Long", bundle: .module)
        case .off: return String(localized: "Off", bundle: .module)
        }
    }
}

public struct SpeakToChatConfigState: Equatable, Sendable {
    public var sensitivity: SpeakToChatSensitivity
    public var timeout: SpeakToChatTimeout

    public init(sensitivity: SpeakToChatSensitivity, timeout: SpeakToChatTimeout) {
        self.sensitivity = sensitivity
        self.timeout = timeout
    }
}
