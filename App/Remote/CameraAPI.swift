import Foundation

struct CameraAPIError: LocalizedError, Equatable {
    let code: Int
    let message: String
    var errorDescription: String? { "\(message) (\(code))" }
}

struct CameraAPI {
    let endpoint: URL

    static func decode(_ data: Data) throws -> [Any] { [] }
    static func firstURL(_ result: [Any]) -> URL? { nil }
}
