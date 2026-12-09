import Foundation

enum CameraMode: Equatable {
    case transfer
    case remote(endpoint: URL)
    case unreachable
}

enum DescriptorParser {
    static func cameraEndpoint(fromScalarDD xml: Data) -> URL? {
        nil
    }
}
