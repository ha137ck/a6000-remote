import Foundation

enum SettingKind: String, CaseIterable {
    case fNumber = "FNumber"
    case shutterSpeed = "ShutterSpeed"
    case isoSpeedRate = "IsoSpeedRate"
    case exposureCompensation = "ExposureCompensation"
    case whiteBalance = "WhiteBalance"
    case selfTimer = "SelfTimer"
}

struct CameraSetting: Equatable {
    let kind: SettingKind
    let current: String
    let candidates: [String]
    let step: Int
}

extension SettingKind {
    var label: String {
        switch self {
        case .fNumber: return "Diaframma"
        case .shutterSpeed: return "Tempo"
        case .isoSpeedRate: return "ISO"
        case .exposureCompensation: return "Esposizione"
        case .whiteBalance: return "Bil. bianco"
        case .selfTimer: return "Autoscatto"
        }
    }

    var setMethod: String { "set\(rawValue)" }

    func setParams(_ value: String) -> [Any] {
        switch self {
        case .selfTimer, .exposureCompensation: return [Int(value) ?? 0]
        case .whiteBalance: return [value, false, -1]
        default: return [value]
        }
    }

    func display(_ value: String, step: Int) -> String {
        guard self == .exposureCompensation, let i = Int(value) else { return value }
        return String(format: "%+.1f EV", Double(i) / (step == 2 ? 2 : 3))
    }
}
