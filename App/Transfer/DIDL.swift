import Foundation

struct CameraItem: Identifiable, Hashable {
    let id: String
    let title: String
    let thumbnailURL: URL?
    let originalURL: URL?
    let size: Int64?

    var isRawOnly: Bool { originalURL == nil }
    var key: String { "\(title)|\(size ?? 0)" }
}

enum DIDL {
    static func parseBrowseResponse(_ data: Data) throws -> (didl: String, returned: Int, total: Int) {
        ("", 0, 0)
    }

    static func parse(_ didl: String) -> (containerIDs: [String], items: [CameraItem]) {
        ([], [])
    }
}
