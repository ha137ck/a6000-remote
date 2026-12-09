import XCTest
@testable import A6000

final class LocalNetworkTests: XCTestCase {
    func testFirstHostSendToSmartphone() {
        // Valori reali dalla a6000 in "Invia a smartphone": iPhone 10.0.1.1, router 10.0.0.1.
        XCTAssertEqual(LocalNetwork.firstHost(ip: "10.0.1.1", mask: "255.255.0.0"), "10.0.0.1")
    }

    func testFirstHostSmartRemote() {
        XCTAssertEqual(LocalNetwork.firstHost(ip: "192.168.122.37", mask: "255.255.255.0"), "192.168.122.1")
    }

    func testFirstHostInvalid() {
        XCTAssertNil(LocalNetwork.firstHost(ip: "abc", mask: "255.255.255.0"))
    }

    func testCandidatesUniqueAndOrdered() {
        XCTAssertEqual(LocalNetwork.candidateHosts(derived: "10.0.0.1"), ["10.0.0.1", "192.168.122.1"])
        XCTAssertEqual(LocalNetwork.candidateHosts(derived: "192.168.122.1"), ["192.168.122.1", "10.0.0.1"])
        XCTAssertEqual(LocalNetwork.candidateHosts(derived: nil), ["192.168.122.1", "10.0.0.1"])
    }
}
