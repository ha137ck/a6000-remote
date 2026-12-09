import Foundation

enum ContentDirectory {
    // Niente X_TransferStart/XPushList: la a6000 in DmsDesc.xml espone solo ContentDirectory, ConnectionManager e DigitalImaging.
    typealias Fetch = (_ objectID: String, _ start: Int) async throws -> Data

    static func listAll(host: String, onItems: @MainActor ([CameraItem]) -> Void) async throws -> [CameraItem] {
        let controlURL = URL(string: "http://\(host):64321/upnp/control/ContentDirectory")!
        return try await listAll(fetch: { id, start in
            try await HTTP.soap(
                url: controlURL,
                action: "urn:schemas-upnp-org:service:ContentDirectory:1#Browse",
                body: browseBody(objectID: id, start: start))
        }, onItems: onItems)
    }

    // onItems riceve le foto di ogni cartella appena lette: con PhotoRoot le cartelle sono tante e ognuna costa ~2 s.
    static func listAll(fetch: Fetch, onItems: @MainActor ([CameraItem]) -> Void) async throws -> [CameraItem] {
        // PushRoot = foto scelte sulla fotocamera; PhotoRoot = tutte. Se PushRoot fallisce o è vuota si prova PhotoRoot.
        var items: [CameraItem] = []
        var pushFailed = false
        do { items = try await browseTree("PushRoot", fetch, onItems) } catch { pushFailed = true }
        if items.isEmpty {
            do {
                items = try await browseTree("PhotoRoot", fetch, onItems)
            } catch {
                if pushFailed { throw error } // nessuna delle due risponde: errore vero
            }
        }
        return items.sorted { $0.title > $1.title }
    }

    private static func browseTree(_ objectID: String, _ fetch: Fetch,
                                   _ onItems: @MainActor ([CameraItem]) -> Void) async throws -> [CameraItem] {
        var items: [CameraItem] = []
        var start = 0
        while true {
            let page = try DIDL.parseBrowseResponse(try await fetch(objectID, start))
            let parsed = DIDL.parse(page.didl)
            await DiagLog.shared.add("Browse \(objectID): \(parsed.items.count) foto, \(parsed.containerIDs.count) cartelle"
                + (parsed.items.first.map { " — es. \($0.title) anteprima \($0.thumbnailURL?.absoluteString ?? "nessuna")" } ?? ""))
            items += parsed.items
            if !parsed.items.isEmpty { await onItems(parsed.items) }
            for id in parsed.containerIDs {
                items += try await browseTree(id, fetch, onItems)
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
