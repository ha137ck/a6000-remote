import XCTest
@testable import A6000

final class DIDLTests: XCTestCase {
    private func didl(_ body: String) -> String {
        """
        <DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">\(body)</DIDL-Lite>
        """
    }

    func testParseBrowseResponse() throws {
        let inner = didl("<item id=\"1\"><dc:title>A.JPG</dc:title></item>")
        let escaped = inner
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        let envelope = """
        <?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:BrowseResponse xmlns:u="urn:schemas-upnp-org:service:ContentDirectory:1"><Result>\(escaped)</Result><NumberReturned>2</NumberReturned><TotalMatches>5</TotalMatches><UpdateID>1</UpdateID></u:BrowseResponse></s:Body></s:Envelope>
        """
        let r = try DIDL.parseBrowseResponse(Data(envelope.utf8))
        XCTAssertEqual(r.returned, 2)
        XCTAssertEqual(r.total, 5)
        XCTAssertTrue(r.didl.hasPrefix("<DIDL-Lite"))
    }

    func testParseItemPicksLargestSizedRes() {
        let xml = didl("""
        <item id="04_02_0123" parentID="04_02" restricted="1"><dc:title>DSC01234.JPG</dc:title><upnp:class>object.item.imageItem.photo</upnp:class>\
        <res protocolInfo="http-get:*:image/jpeg:DLNA.ORG_PN=JPEG_TN">http://192.168.122.1:60151/TN_DSC01234.JPG</res>\
        <res protocolInfo="http-get:*:image/jpeg:DLNA.ORG_PN=JPEG_SM">http://192.168.122.1:60151/SM_DSC01234.JPG</res>\
        <res protocolInfo="http-get:*:image/jpeg:DLNA.ORG_PN=JPEG_LRG">http://192.168.122.1:60151/LRG_DSC01234.JPG</res>\
        <res protocolInfo="http-get:*:image/jpeg:*" size="8123456">http://192.168.122.1:60151/ORG_DSC01234.JPG</res></item>
        """)
        let items = DIDL.parse(xml).items
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].title, "DSC01234.JPG")
        XCTAssertEqual(items[0].originalURL, URL(string: "http://192.168.122.1:60151/ORG_DSC01234.JPG"))
        XCTAssertEqual(items[0].size, 8123456)
        XCTAssertEqual(items[0].thumbnailURL, URL(string: "http://192.168.122.1:60151/TN_DSC01234.JPG"))
        XCTAssertFalse(items[0].isRawOnly)
        // anteprima a schermo intero: la versione grande, non l'originale da ~10 MB
        XCTAssertEqual(items[0].previewURL, URL(string: "http://192.168.122.1:60151/LRG_DSC01234.JPG"))
    }

    func testPreviewFallsBackToOriginalWithoutLarge() {
        let xml = didl("""
        <item id="5"><dc:title>DSC00005.JPG</dc:title>\
        <res protocolInfo="http-get:*:image/jpeg:DLNA.ORG_PN=JPEG_TN">http://x/TN.JPG</res>\
        <res protocolInfo="http-get:*:image/jpeg:*" size="10">http://x/ORG.JPG</res></item>
        """)
        XCTAssertEqual(DIDL.parse(xml).items[0].previewURL, URL(string: "http://x/ORG.JPG"))
    }

    func testRawOnlyItem() {
        let xml = didl("""
        <item id="9"><dc:title>DSC01235.ARW</dc:title>\
        <res protocolInfo="http-get:*:image/jpeg:DLNA.ORG_PN=JPEG_TN">http://x/TN.JPG</res>\
        <res protocolInfo="http-get:*:image/jpeg:DLNA.ORG_PN=JPEG_LRG">http://x/LRG.JPG</res></item>
        """)
        let items = DIDL.parse(xml).items
        XCTAssertEqual(items.count, 1)
        XCTAssertTrue(items[0].isRawOnly)
        XCTAssertNil(items[0].size)
        XCTAssertEqual(items[0].previewURL, URL(string: "http://x/LRG.JPG"))
    }

    func testContainers() {
        let xml = didl("""
        <container id="03_01" parentID="PhotoRoot"><dc:title>2026-12-01</dc:title></container>\
        <container id="03_02" parentID="PhotoRoot"><dc:title>2026-12-02</dc:title></container>
        """)
        XCTAssertEqual(DIDL.parse(xml).containerIDs, ["03_01", "03_02"])
    }

    func testKeyStable() {
        let a = CameraItem(id: "1", title: "DSC00001.JPG", thumbnailURL: nil, originalURL: nil, size: 100)
        let b = CameraItem(id: "2", title: "DSC00001.JPG", thumbnailURL: nil, originalURL: nil, size: 200)
        XCTAssertNotEqual(a.key, b.key)
    }
}
