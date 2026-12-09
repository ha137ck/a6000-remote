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

    var getMethod: String { "getAvailable\(rawValue)" }
    var setMethod: String { "set\(rawValue)" }

    func parse(_ r: [Any]) -> CameraSetting? {
        switch self {
        case .exposureCompensation:
            // [corrente, max, min, step] in indici; step 1 = 1/3 EV, 2 = 1/2 EV
            guard r.count >= 4, let cur = r[0] as? Int, let max = r[1] as? Int,
                  let min = r[2] as? Int, let step = r[3] as? Int, min <= max else { return nil }
            return CameraSetting(kind: self, current: "\(cur)", candidates: (min...max).map(String.init), step: step)
        case .whiteBalance:
            guard r.count >= 2, let cur = (r[0] as? [String: Any])?["whiteBalanceMode"] as? String,
                  let list = r[1] as? [[String: Any]] else { return nil }
            return CameraSetting(kind: self, current: cur,
                                 candidates: list.compactMap { $0["whiteBalanceMode"] as? String }, step: 1)
        default:
            guard r.count >= 2, let list = r[1] as? [Any] else { return nil }
            return CameraSetting(kind: self, current: "\(r[0])", candidates: list.map { "\($0)" }, step: 1)
        }
    }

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
