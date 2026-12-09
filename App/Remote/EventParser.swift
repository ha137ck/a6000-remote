import Foundation

enum EventParser {
    static func apiNames(from result: [Any]) -> Set<String>? { nil }
    static func settings(from result: [Any]) -> [SettingKind: CameraSetting] { [:] }
}

extension CameraSetting {
    func isEditable(apis: Set<String>) -> Bool { false }
}
