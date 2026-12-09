import XCTest
@testable import A6000

final class EventParserTests: XCTestCase {
    // Forma reale osservata dalla a6000 (Smart Remote incorporato): array indicizzato con null e liste vuote.
    private let full: [Any] = [
        ["type": "availableApiList", "names": ["getEvent", "actTakePicture", "setExposureCompensation"]],
        ["type": "cameraStatus", "cameraStatus": "IDLE"],
        NSNull(), [], [],
        [["type": "whiteBalance", "currentWhiteBalanceMode": "Auto WB", "checkAvailability": true]],
        ["type": "selfTimer", "currentSelfTimer": 0, "selfTimerCandidates": [0, 2]],
        ["type": "exposureCompensation", "currentExposureCompensation": 0,
         "maxExposureCompensation": 15, "minExposureCompensation": -15, "stepIndexOfExposureCompensation": 1],
        ["type": "isoSpeedRate", "currentIsoSpeedRate": "AUTO", "isoSpeedRateCandidates": ["AUTO", "100", "200"]],
        ["type": "fNumber", "currentFNumber": "5.6", "fNumberCandidates": ["3.5", "5.6"]],
        ["type": "shutterSpeed", "currentShutterSpeed": "1/125", "shutterSpeedCandidates": ["1/60", "1/125"]],
    ]

    func testApiNames() {
        XCTAssertEqual(EventParser.apiNames(from: full), ["getEvent", "actTakePicture", "setExposureCompensation"])
        XCTAssertNil(EventParser.apiNames(from: [NSNull()]))
    }

    func testSettingsFromEvent() {
        let s = EventParser.settings(from: full)
        XCTAssertEqual(s[.isoSpeedRate], CameraSetting(kind: .isoSpeedRate, current: "AUTO", candidates: ["AUTO", "100", "200"], step: 1))
        XCTAssertEqual(s[.fNumber]?.current, "5.6")
        XCTAssertEqual(s[.shutterSpeed]?.candidates, ["1/60", "1/125"])
        XCTAssertEqual(s[.selfTimer]?.candidates, ["0", "2"])
        XCTAssertEqual(s[.exposureCompensation]?.candidates.count, 31)
        XCTAssertEqual(s[.exposureCompensation]?.current, "0")
        XCTAssertEqual(s[.whiteBalance]?.current, "Auto WB")
    }

    func testPartialEventHasOnlyChangedKeys() {
        let partial: [Any] = [NSNull(), NSNull(),
                              ["type": "fNumber", "currentFNumber": "8.0", "fNumberCandidates": ["5.6", "8.0"]]]
        let s = EventParser.settings(from: partial)
        XCTAssertEqual(Array(s.keys), [.fNumber])
        XCTAssertEqual(s[.fNumber]?.current, "8.0")
    }

    func testEditableOnlyWithSetMethodAndChoices() {
        let s = CameraSetting(kind: .isoSpeedRate, current: "AUTO", candidates: ["AUTO", "100"], step: 1)
        XCTAssertFalse(s.isEditable(apis: ["getEvent"]))
        XCTAssertTrue(s.isEditable(apis: ["setIsoSpeedRate"]))
        let single = CameraSetting(kind: .exposureCompensation, current: "0", candidates: ["0"], step: 1)
        XCTAssertFalse(single.isEditable(apis: ["setExposureCompensation"]))
    }
}
