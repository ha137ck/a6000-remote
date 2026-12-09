import Foundation

/// Interpreta il risultato di getEvent: array indicizzato con oggetti, liste di oggetti o null.
/// Con il long polling la fotocamera manda solo ciò che è cambiato, quindi il risultato va unito allo stato esistente.
enum EventParser {
    static func apiNames(from result: [Any]) -> Set<String>? {
        guard let entry = entries(result).first(where: { $0["type"] as? String == "availableApiList" }),
              let names = entry["names"] as? [String] else { return nil }
        return Set(names)
    }

    static func settings(from result: [Any]) -> [SettingKind: CameraSetting] {
        var out: [SettingKind: CameraSetting] = [:]
        for e in entries(result) {
            guard let type = e["type"] as? String else { continue }
            switch type {
            case "exposureCompensation":
                guard let cur = e["currentExposureCompensation"] as? Int,
                      let max = e["maxExposureCompensation"] as? Int,
                      let min = e["minExposureCompensation"] as? Int, min <= max else { continue }
                out[.exposureCompensation] = CameraSetting(
                    kind: .exposureCompensation, current: "\(cur)",
                    candidates: (min...max).map(String.init),
                    step: e["stepIndexOfExposureCompensation"] as? Int ?? 1)
            case "whiteBalance":
                guard let cur = e["currentWhiteBalanceMode"] as? String else { continue }
                out[.whiteBalance] = CameraSetting(kind: .whiteBalance, current: cur, candidates: [], step: 1)
            default:
                // fNumber, shutterSpeed, isoSpeedRate, selfTimer: currentX + xCandidates
                guard let kind = SettingKind.allCases.first(where: { $0.eventType == type }),
                      let cur = e["current\(kind.rawValue)"] else { continue }
                let candidates = (e["\(type)Candidates"] as? [Any] ?? []).map { "\($0)" }
                out[kind] = CameraSetting(kind: kind, current: "\(cur)", candidates: candidates, step: 1)
            }
        }
        return out
    }

    private static func entries(_ result: [Any]) -> [[String: Any]] {
        result.flatMap { el -> [[String: Any]] in
            if let d = el as? [String: Any] { return [d] }
            return el as? [[String: Any]] ?? []
        }
    }
}

extension SettingKind {
    /// "FNumber" → "fNumber", "IsoSpeedRate" → "isoSpeedRate"
    var eventType: String { rawValue.prefix(1).lowercased() + rawValue.dropFirst() }
}

extension CameraSetting {
    func isEditable(apis: Set<String>) -> Bool {
        candidates.count > 1 && apis.contains(kind.setMethod)
    }
}
