import Foundation

struct CameraItem: Identifiable, Hashable {
    let id: String
    let title: String
    let thumbnailURL: URL?
    let originalURL: URL?
    let size: Int64?
    var previewURL: URL? = nil

    var isRawOnly: Bool { originalURL == nil }
    var key: String { "\(title)|\(size ?? 0)" }
}

struct DIDLError: LocalizedError {
    let errorDescription: String?
}

enum DIDL {
    static func parseBrowseResponse(_ data: Data) throws -> (didl: String, returned: Int, total: Int) {
        let d = TextCollector(wanted: ["Result", "NumberReturned", "TotalMatches"])
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        guard let didl = d.values["Result"] else {
            throw DIDLError(errorDescription: "Risposta Browse senza <Result>")
        }
        return (didl, Int(d.values["NumberReturned"] ?? "") ?? 0, Int(d.values["TotalMatches"] ?? "") ?? 0)
    }

    static func parse(_ didl: String) -> (containerIDs: [String], items: [CameraItem]) {
        let d = DIDLDelegate()
        let p = XMLParser(data: Data(didl.utf8))
        p.delegate = d
        p.parse()
        return (d.containerIDs, d.items)
    }
}

private final class TextCollector: NSObject, XMLParserDelegate {
    let wanted: Set<String>
    var values: [String: String] = [:]
    private var text = ""

    init(wanted: Set<String>) { self.wanted = wanted }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) { text = "" }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
                qualifiedName: String?) {
        let n = localName(name)
        if wanted.contains(n) { values[n] = text.trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}

private final class DIDLDelegate: NSObject, XMLParserDelegate {
    var containerIDs: [String] = []
    var items: [CameraItem] = []

    private var itemID: String?
    private var title = ""
    private var res: [(protocolInfo: String, size: Int64?, url: String)] = []
    private var resAttrs: [String: String] = [:]
    private var text = ""

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        text = ""
        switch localName(name) {
        case "container": if let id = attributes["id"] { containerIDs.append(id) }
        case "item": itemID = attributes["id"]; title = ""; res = []
        case "res": resAttrs = attributes
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
                qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch localName(name) {
        case "title": if itemID != nil { title = value }
        case "res":
            res.append((resAttrs["protocolInfo"] ?? "", resAttrs["size"].flatMap { Int64($0) }, value))
        case "item":
            guard let id = itemID else { return }
            let original = res.filter { $0.size != nil }.max { $0.size! < $1.size! }
            let thumb = res.first { $0.protocolInfo.contains("JPEG_TN") }
                ?? res.first { $0.protocolInfo.contains("_SM") }
            // schermo intero: LRG basta ed è molto più leggera dell'originale
            let preview = res.first { $0.protocolInfo.contains("JPEG_LRG") } ?? original
                ?? res.first { $0.protocolInfo.contains("JPEG_SM") } ?? thumb
            items.append(CameraItem(id: id, title: title,
                                    thumbnailURL: thumb.flatMap { URL(string: $0.url) },
                                    originalURL: original.flatMap { URL(string: $0.url) },
                                    size: original?.size,
                                    previewURL: preview.flatMap { URL(string: $0.url) }))
            itemID = nil
        default: break
        }
    }
}
