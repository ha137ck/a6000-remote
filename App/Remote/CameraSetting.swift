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
    func parse(_ result: [Any]) -> CameraSetting? { nil }
    func setParams(_ value: String) -> [Any] { [] }
    func display(_ value: String, step: Int) -> String { "" }
}
