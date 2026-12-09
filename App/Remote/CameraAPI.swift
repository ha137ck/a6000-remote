import Foundation

struct CameraAPIError: LocalizedError, Equatable {
    let code: Int
    let message: String
    var errorDescription: String? { "\(message) (\(code))" }
}

/// Client JSON-RPC della Sony Camera Remote API.
struct CameraAPI {
    let endpoint: URL

    func call(_ method: String, _ params: [Any] = [], timeout: TimeInterval = 10) async throws -> [Any] {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "method": method, "params": params, "id": 1, "version": "1.0",
        ] as [String: Any])
        return try Self.decode(try await HTTP.send(req, timeout: timeout))
    }

    /// Scatta; se la fotocamera è ancora occupata (40403, es. tempi lunghi) attende la fine con awaitTakePicture.
    func takePicture() async throws -> URL? {
        do {
            return Self.firstURL(try await call("actTakePicture", timeout: 30))
        } catch let e as CameraAPIError where e.code == 40403 {
            for _ in 0..<10 {
                do {
                    return Self.firstURL(try await call("awaitTakePicture", timeout: 60))
                } catch let e as CameraAPIError where e.code == 40403 {
                    continue
                }
            }
            throw e
        }
    }

    static func decode(_ data: Data) throws -> [Any] {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CameraAPIError(code: -1, message: "Risposta non valida")
        }
        if let err = obj["error"] as? [Any] {
            throw CameraAPIError(code: err.first as? Int ?? -1, message: err.count > 1 ? "\(err[1])" : "")
        }
        return obj["result"] as? [Any] ?? []
    }

    static func firstURL(_ result: [Any]) -> URL? {
        if let s = (result.first as? [String])?.first { return URL(string: s) }
        if let s = result.first as? String { return URL(string: s) }
        return nil
    }
}
