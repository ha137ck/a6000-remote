import XCTest
@testable import A6000

@MainActor
final class ImporterTests: XCTestCase {
    private struct Boom: Error {}

    private func item(_ n: Int, raw: Bool = false) -> CameraItem {
        CameraItem(id: "\(n)", title: "DSC0000\(n).JPG", thumbnailURL: nil,
                   originalURL: raw ? nil : URL(string: "http://x/\(n).JPG"), size: raw ? nil : Int64(n * 100))
    }

    private func freshStore() -> ImportedStore {
        ImportedStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    }

    func testMarksOnlySuccessful() async {
        let store = freshStore()
        let items = [item(1), item(2), item(3)]
        let errors = await Importer.run(items, store: store, save: { url in
            if url.lastPathComponent == "2.JPG" { throw Boom() }
        }, progress: { _ in })
        XCTAssertTrue(store.contains(items[0].key))
        XCTAssertFalse(store.contains(items[1].key))
        XCTAssertTrue(store.contains(items[2].key))
        XCTAssertEqual(errors.count, 1)
        XCTAssertEqual(errors.first?.0, items[1])
    }

    func testSkipsRawOnly() async {
        var calls = 0
        _ = await Importer.run([item(1, raw: true)], store: freshStore(), save: { _ in calls += 1 }, progress: { _ in })
        XCTAssertEqual(calls, 0)
    }

    func testStorePersists() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        ImportedStore(defaults: defaults).insert("a|1")
        XCTAssertTrue(ImportedStore(defaults: defaults).contains("a|1"))
    }
}
