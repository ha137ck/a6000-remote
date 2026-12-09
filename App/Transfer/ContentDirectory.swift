import Foundation

enum ContentDirectory {
    // Niente X_TransferStart/XPushList: la a6000 in DmsDesc.xml espone solo ContentDirectory, ConnectionManager e DigitalImaging.
    static func listAll(host: String) async throws -> [CameraItem] {
        let controlURL = URL(string: "http://\(host):64321/upnp/control/ContentDirectory")!
        // PushRoot = foto scelte sulla fotocamera; PhotoRoot = tutte. Se PushRoot fallisce o è vuota si prova PhotoRoot.
        var items: [CameraItem] = []
        var pushFailed = false
        do { items = try await browseTree("PushRoot", controlURL) } catch { pushFailed = true }
        if items.isEmpty {
            do {
                items = try await browseTree("PhotoRoot", controlURL)
            } catch {
                if pushFailed { throw error } // nessuna delle due risponde: errore vero
            }
        }
        return items.sorted { $0.title > $1.title }
    }

    private static func browseTree(_ objectID: String, _ controlURL: URL) async throws -> [CameraItem] {
        var items: [CameraItem] = []
        var start = 0
        while true {
            let data = try await HTTP.soap(
                url: controlURL,
                action: "urn:schemas-upnp-org:service:ContentDirectory:1#Browse",
                body: browseBody(objectID: objectID, start: start))
            let page = try DIDL.parseBrowseResponse(data)
            let parsed = DIDL.parse(page.didl)
            items += parsed.items
            for id in parsed.containerIDs {
                items += try await browseTree(id, controlURL)
            }
            start += page.returned
            if page.returned == 0 || start >= page.total { break }
        }
        return items
    }

    private static func browseBody(objectID: String, start: Int) -> String {
        let id = objectID
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return #"<u:Browse xmlns:u="urn:schemas-upnp-org:service:ContentDirectory:1">"#
            + "<ObjectID>\(id)</ObjectID><BrowseFlag>BrowseDirectChildren</BrowseFlag><Filter>*</Filter>"
            + "<StartingIndex>\(start)</StartingIndex><RequestedCount>9999</RequestedCount><SortCriteria></SortCriteria></u:Browse>"
    }
}
