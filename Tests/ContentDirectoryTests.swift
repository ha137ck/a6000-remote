import XCTest
@testable import A6000

final class ContentDirectoryTests: XCTestCase {
    private func response(_ body: String, returned: Int) -> Data {
        let didl = """
        <DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" xmlns:dc="http://purl.org/dc/elements/1.1/">\(body)</DIDL-Lite>
        """
        let escaped = didl
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return Data("""
        <?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:BrowseResponse xmlns:u="urn:schemas-upnp-org:service:ContentDirectory:1"><Result>\(escaped)</Result><NumberReturned>\(returned)</NumberReturned><TotalMatches>\(returned)</TotalMatches></u:BrowseResponse></s:Body></s:Envelope>
        """.utf8)
    }

    private func item(_ id: String) -> String {
        "<item id=\"\(id)\"><dc:title>\(id).JPG</dc:title><res protocolInfo=\"http-get:*:image/jpeg:*\" size=\"1\">http://x/\(id)</res></item>"
    }

    // PushRoot fallisce (701), PhotoRoot ha due cartelle: le foto arrivano una cartella alla volta, non tutte alla fine.
    @MainActor func testFallbackToPhotoRootReportsItemsPerFolder() async throws {
        let tree: [String: Data] = [
            "PhotoRoot": response("<container id=\"D1\"/><container id=\"D2\"/>", returned: 2),
            "D1": response(item("A"), returned: 1),
            "D2": response(item("B"), returned: 1),
        ]
        var batches: [[String]] = []
        let all = try await ContentDirectory.listAll(
            fetch: { id, _ in
                guard let d = tree[id] else { throw HTTPError.status(500, body: "701") }
                return d
            },
            onItems: { batches.append($0.map(\.title)) })
        XCTAssertEqual(batches, [["A.JPG"], ["B.JPG"]])
        XCTAssertEqual(all.map(\.title), ["B.JPG", "A.JPG"])
    }
}
