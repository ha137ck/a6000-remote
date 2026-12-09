import Foundation

enum CameraMode: Equatable {
    case transfer(host: String)
    case remote(endpoint: URL)
    case unreachable
}

enum DescriptorParser {
    static func cameraEndpoint(fromScalarDD xml: Data) -> URL? {
        let d = ScalarDDDelegate()
        let p = XMLParser(data: xml)
        p.delegate = d
        p.parse()
        return d.endpoint
    }
}

private final class ScalarDDDelegate: NSObject, XMLParserDelegate {
    var endpoint: URL?
    private var text = ""
    private var type = ""
    private var actionURL = ""

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        text = ""
        if localName(name) == "X_ScalarWebAPI_Service" { type = ""; actionURL = "" }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
                qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch localName(name) {
        case "X_ScalarWebAPI_ServiceType": type = value
        case "X_ScalarWebAPI_ActionList_URL": actionURL = value
        case "X_ScalarWebAPI_Service":
            if type == "camera", endpoint == nil, let base = URL(string: actionURL) {
                endpoint = base.appendingPathComponent("camera")
            }
        default: break
        }
    }
}

func localName(_ qualified: String) -> String {
    qualified.split(separator: ":").last.map(String.init) ?? qualified
}

func detectMode() async -> CameraMode {
    let wifi = LocalNetwork.wifiAddress()
    let derived = wifi.flatMap { LocalNetwork.firstHost(ip: $0.ip, mask: $0.mask) }
    await DiagLog.shared.add("Wi-Fi iPhone: \(wifi.map { "\($0.ip) / \($0.mask)" } ?? "non collegato") → fotocamera: \(derived ?? "?")")
    for host in LocalNetwork.candidateHosts(derived: derived) {
        if let mode = await detectMode(host: host) { return mode }
    }
    await DiagLog.shared.add("Fotocamera non raggiungibile")
    return .unreachable
}

private func detectMode(host: String) async -> CameraMode? {
    let base = "http://\(host)"
    // In "Invia a smartphone" la a6000 annuncia DmsDesc.xml; gli altri nomi sono di modelli più recenti.
    for path in ["DmsDesc.xml", "dd.xml", "DmsDescPush.xml"] {
        if (try? await HTTP.send(URLRequest(url: URL(string: "\(base):64321/\(path)")!), timeout: 4)) != nil {
            return .transfer(host: host)
        }
    }
    if let dd = try? await HTTP.send(URLRequest(url: URL(string: "\(base):61000/scalarwebapi_dd.xml")!), timeout: 4),
       let endpoint = DescriptorParser.cameraEndpoint(fromScalarDD: dd) {
        return .remote(endpoint: endpoint)
    }
    let fallback = URL(string: "\(base):8080/sony/camera")!
    var req = URLRequest(url: fallback)
    req.httpMethod = "POST"
    req.httpBody = Data(#"{"method":"getVersions","params":[],"id":1,"version":"1.0"}"#.utf8)
    if let data = try? await HTTP.send(req, timeout: 4),
       let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any], obj["result"] != nil {
        return .remote(endpoint: fallback)
    }
    return nil
}
