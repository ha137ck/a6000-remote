import Foundation

enum ContentDirectory {
    private static let base = "http://192.168.122.1:64321"
    private static let controlURL = URL(string: "\(base)/upnp/control/ContentDirectory")!
    private static let pushListURL = URL(string: "\(base)/upnp/control/XPushList")!

    static func listAll() async throws -> [CameraItem] {
        // Mostra "Trasferimento" sulla fotocamera; X_TransferEnd non viene mai inviato perché chiuderebbe la modalità.
        _ = try? await HTTP.soap(
            url: pushListURL,
            action: "urn:schemas-sony-com:service:XPushList:1#X_TransferStart",
            body: #"<u:X_TransferStart xmlns:u="urn:schemas-sony-com:service:XPushList:1"></u:X_TransferStart>"#)

        // PushRoot = foto scelte sulla fotocamera; PhotoRoot = tutte. Se PushRoot fallisce o è vuota si prova PhotoRoot.
        var items: [CameraItem] = []
        var pushFailed = false
        do { items = try await browseTree("PushRoot") } catch { pushFailed = true }
        if items.isEmpty {
            do {
                items = try await browseTree("PhotoRoot")
            } catch {
                if pushFailed { throw error } // nessuna delle due risponde: errore vero
            }
        }
        return items.sorted { $0.title > $1.title }
    }

    private static func browseTree(_ objectID: String) async throws -> [CameraItem] {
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
                items += try await browseTree(id)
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
