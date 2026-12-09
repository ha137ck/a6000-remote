import Foundation

final class ImportedStore {
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    func contains(_ key: String) -> Bool { false }
    func insert(_ key: String) {}
}

@MainActor
enum Importer {
    static func run(_ items: [CameraItem], store: ImportedStore,
                    save: (URL) async throws -> Void,
                    progress: (Int) -> Void) async -> [(CameraItem, Error)] {
        []
    }
}
