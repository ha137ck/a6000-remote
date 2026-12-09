import XCTest
@testable import A6000

final class CameraAPITests: XCTestCase {
    func testDecodeResult() throws {
        let r = try CameraAPI.decode(Data(#"{"result":[["getEvent","actTakePicture"]],"id":1}"#.utf8))
        XCTAssertEqual(r.first as? [String], ["getEvent", "actTakePicture"])
    }

    func testDecodeError() {
        XCTAssertThrowsError(try CameraAPI.decode(Data(#"{"error":[40403,"Long shooting"],"id":1}"#.utf8))) { e in
            XCTAssertEqual(e as? CameraAPIError, CameraAPIError(code: 40403, message: "Long shooting"))
        }
    }

    func testParseFNumber() {
        let s = SettingKind.fNumber.parse(["5.6", ["3.5", "4.0", "5.6"]])
        XCTAssertEqual(s, CameraSetting(kind: .fNumber, current: "5.6", candidates: ["3.5", "4.0", "5.6"], step: 1))
    }

    func testParseExposureCompensation() {
        let s = SettingKind.exposureCompensation.parse([0, 6, -6, 1])
        XCTAssertEqual(s?.current, "0")
        XCTAssertEqual(s?.candidates.count, 13)
        XCTAssertEqual(s?.candidates.first, "-6")
        XCTAssertEqual(s?.candidates.last, "6")
        XCTAssertEqual(SettingKind.exposureCompensation.display("-3", step: 1), "-1.0 EV")
        XCTAssertEqual(SettingKind.exposureCompensation.display("1", step: 2), "+0.5 EV")
        XCTAssertEqual(SettingKind.fNumber.display("5.6", step: 1), "5.6")
    }

    func testParseWhiteBalance() {
        let raw: [Any] = [["whiteBalanceMode": "Auto WB", "colorTemperature": -1],
                          [["whiteBalanceMode": "Auto WB"], ["whiteBalanceMode": "Daylight"]]]
        let s = SettingKind.whiteBalance.parse(raw)
        XCTAssertEqual(s?.current, "Auto WB")
        XCTAssertEqual(s?.candidates, ["Auto WB", "Daylight"])
    }

    func testParseSelfTimerInts() {
        let s = SettingKind.selfTimer.parse([0, [0, 2, 10]])
        XCTAssertEqual(s?.current, "0")
        XCTAssertEqual(s?.candidates, ["0", "2", "10"])
    }

    func testSetParams() {
        XCTAssertEqual(SettingKind.whiteBalance.setParams("Daylight") as NSArray, ["Daylight", false, -1] as NSArray)
        XCTAssertEqual(SettingKind.selfTimer.setParams("2") as NSArray, [2] as NSArray)
        XCTAssertEqual(SettingKind.fNumber.setParams("4.0") as NSArray, ["4.0"] as NSArray)
    }

    func testPostviewURLExtraction() throws {
        let r = try CameraAPI.decode(Data(#"{"result":[["http://192.168.122.1:8080/postview/pict.jpg"]],"id":1}"#.utf8))
        XCTAssertEqual(CameraAPI.firstURL(r), URL(string: "http://192.168.122.1:8080/postview/pict.jpg"))
    }
}
