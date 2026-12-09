import XCTest
@testable import A6000

final class LiveviewParserTests: XCTestCase {
    private func packet(type: UInt8, payload: Data, padding: Int = 0, seq: UInt16 = 1) -> Data {
        var d = Data([0xFF, type, UInt8(seq >> 8), UInt8(seq & 0xFF), 0, 0, 0, 0])
        var header = Data([0x24, 0x35, 0x68, 0x79])
        let n = payload.count
        header += Data([UInt8((n >> 16) & 0xFF), UInt8((n >> 8) & 0xFF), UInt8(n & 0xFF), UInt8(padding)])
        header += Data(count: 128 - header.count)
        d += header + payload + Data(repeating: 0xAA, count: padding)
        return d
    }

    private let jpeg = Data([0xFF, 0xD8, 0x01, 0x02, 0x03, 0xFF, 0xD9])

    func testSinglePacket() {
        var p = LiveviewParser()
        XCTAssertEqual(p.append(packet(type: 1, payload: jpeg)), [jpeg])
    }

    func testSplitAcrossChunks() {
        var p = LiveviewParser()
        let pk = packet(type: 1, payload: jpeg)
        XCTAssertEqual(p.append(pk.subdata(in: 0..<5)), [])
        XCTAssertEqual(p.append(pk.subdata(in: 5..<70)), [])
        XCTAssertEqual(p.append(pk.subdata(in: 70..<140)), [])
        XCTAssertEqual(p.append(pk.subdata(in: 140..<pk.count)), [jpeg])
    }

    func testTwoPacketsOneChunk() {
        var p = LiveviewParser()
        let second = Data([0xFF, 0xD8, 0x09, 0xFF, 0xD9])
        XCTAssertEqual(p.append(packet(type: 1, payload: jpeg) + packet(type: 1, payload: second, seq: 2)), [jpeg, second])
    }

    func testSkipsNonImage() {
        var p = LiveviewParser()
        let info = Data(repeating: 0x11, count: 40)
        XCTAssertEqual(p.append(packet(type: 2, payload: info) + packet(type: 1, payload: jpeg)), [jpeg])
    }

    func testResyncAfterGarbage() {
        var p = LiveviewParser()
        XCTAssertEqual(p.append(Data([0x00, 0x13, 0x37]) + packet(type: 1, payload: jpeg)), [jpeg])
    }

    func testPaddingSkipped() {
        var p = LiveviewParser()
        let second = Data([0xFF, 0xD8, 0x42, 0xFF, 0xD9])
        XCTAssertEqual(p.append(packet(type: 1, payload: jpeg, padding: 4) + packet(type: 1, payload: second)), [jpeg, second])
    }
}
