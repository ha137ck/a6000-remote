import Foundation

/// La a6000 cambia indirizzo secondo la modalità: Smart Remote = 192.168.122.1, Invia a smartphone = 10.0.0.1.
/// iOS non espone il router, quindi lo si ricava come primo host della sottorete Wi-Fi.
enum LocalNetwork {
    static let knownHosts = ["192.168.122.1", "10.0.0.1"]

    static func firstHost(ip: String, mask: String) -> String? {
        guard let i = parse(ip), let m = parse(mask) else { return nil }
        return format((i & m) + 1)
    }

    static func candidateHosts(derived: String?) -> [String] {
        var out: [String] = []
        for h in [derived].compactMap({ $0 }) + knownHosts where !out.contains(h) { out.append(h) }
        return out
    }

    /// IPv4 e maschera dell'interfaccia Wi-Fi (en0), se collegata.
    static func wifiAddress() -> (ip: String, mask: String)? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let a = p.pointee
            guard String(cString: a.ifa_name) == "en0", let addr = a.ifa_addr, let mask = a.ifa_netmask,
                  addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            return (numeric(addr), numeric(mask))
        }
        return nil
    }

    private static func numeric(_ sa: UnsafeMutablePointer<sockaddr>) -> String {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        getnameinfo(sa, socklen_t(sa.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
        return String(cString: host)
    }

    private static func parse(_ s: String) -> UInt32? {
        let parts = s.split(separator: ".").compactMap { UInt32($0) }
        guard parts.count == 4, parts.allSatisfy({ $0 <= 255 }) else { return nil }
        return parts.reduce(0) { $0 << 8 | $1 }
    }

    private static func format(_ v: UInt32) -> String {
        [24, 16, 8, 0].map { String((v >> UInt32($0)) & 0xFF) }.joined(separator: ".")
    }
}
