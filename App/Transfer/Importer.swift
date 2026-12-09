import Foundation

final class ImportedStore {
    private let defaults: UserDefaults
    private let key = "importedKeys"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func contains(_ k: String) -> Bool {
        (defaults.stringArray(forKey: key) ?? []).contains(k)
    }

    func insert(_ k: String) {
        var all = defaults.stringArray(forKey: key) ?? []
        guard !all.contains(k) else { return }
        all.append(k)
        defaults.set(all, forKey: key)
    }
}

@MainActor
enum Importer {
    /// Scarica in sequenza; marca come importato solo ciò che è stato salvato davvero.
    static func run(_ items: [CameraItem], store: ImportedStore,
                    save: (URL) async throws -> Void,
                    progress: (Int) -> Void) async -> [(CameraItem, Error)] {
        var errors: [(CameraItem, Error)] = []
        var done = 0
        for item in items {
            guard let url = item.originalURL else { continue }
            do {
                try await save(url)
                store.insert(item.key)
            } catch {
                errors.append((item, error))
            }
            done += 1
            progress(done)
        }
        return errors
    }
}
