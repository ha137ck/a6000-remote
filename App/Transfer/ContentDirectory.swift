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
        return items // niente ordinamento per nome: dopo DSC09999 la numerazione riparte da DSC00001
    }

    // La fotocamera elenca dal più vecchio, ~50 voci per pagina e 2–5 s a pagina: si legge la prima pagina
    // per sapere il totale, poi le altre dall'ultima, e le cartelle dall'ultima. Risultato: dal più recente.
    private static func browseTree(_ objectID: String, _ fetch: Fetch,
                                   _ onItems: @MainActor ([CameraItem]) -> Void) async throws -> [CameraItem] {
        let first = try await browsePage(objectID, 0, fetch)
        var containers = first.parsed.containerIDs
        var items: [CameraItem] = []
        if first.returned > 0 {
            for start in stride(from: first.returned, to: first.total, by: first.returned).reversed() {
                let page = try await browsePage(objectID, start, fetch)
                // le pagine arrivano a ritroso: le cartelle di ognuna vanno subito dopo quelle della prima pagina
                containers.insert(contentsOf: page.parsed.containerIDs, at: first.parsed.containerIDs.count)
                items += await report(page.parsed.items, onItems)
            }
        }
        items += await report(first.parsed.items, onItems)
        for id in containers.reversed() {
            items += try await browseTree(id, fetch, onItems)
        }
        return items
    }

    private static func report(_ pageItems: [CameraItem],
                               _ onItems: @MainActor ([CameraItem]) -> Void) async -> [CameraItem] {
        let newestFirst = Array(pageItems.reversed())
        if !newestFirst.isEmpty { await onItems(newestFirst) }
        return newestFirst
    }

    private static func browsePage(_ objectID: String, _ start: Int,
                                   _ fetch: Fetch) async throws -> (parsed: (containerIDs: [String], items: [CameraItem]), returned: Int, total: Int) {
        let page = try DIDL.parseBrowseResponse(try await fetch(objectID, start))
        let parsed = DIDL.parse(page.didl)
        await DiagLog.shared.add("Browse \(objectID) da \(start): \(parsed.items.count) foto, \(parsed.containerIDs.count) cartelle, totale \(page.total)"
            + (parsed.items.first.map { " — es. \($0.title)" } ?? ""))
        return (parsed, page.returned, page.total)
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
