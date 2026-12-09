import Foundation

enum HTTPError: LocalizedError {
    case status(Int, body: String)

    var errorDescription: String? {
        switch self {
        case let .status(code, body): return "HTTP \(code): \(body.prefix(200))"
        }
    }
}

enum HTTP {
    static func send(_ req: URLRequest, timeout: TimeInterval = 10) async throws -> Data {
        var req = req
        req.timeoutInterval = timeout
        let label = "\(req.httpMethod ?? "GET") \(req.url?.absoluteString ?? "?")"
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let body = String(decoding: data.prefix(500), as: UTF8.self)
            await DiagLog.shared.add("\(label) → \(code) \(body)")
            guard (200..<300).contains(code) else { throw HTTPError.status(code, body: body) }
            return data
        } catch let e as HTTPError {
            throw e
        } catch {
            await DiagLog.shared.add("\(label) → ERRORE \(error.localizedDescription)")
            throw error
        }
    }

    static func get(_ url: URL) async throws -> Data {
        try await send(URLRequest(url: url))
    }

    static func soap(url: URL, action: String, body: String) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("\"\(action)\"", forHTTPHeaderField: "SOAPACTION")
        req.setValue("text/xml; charset=\"utf-8\"", forHTTPHeaderField: "Content-Type")
        let envelope = """
        <?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body>\(body)</s:Body></s:Envelope>
        """
        req.httpBody = Data(envelope.utf8)
        return try await send(req)
    }
}
