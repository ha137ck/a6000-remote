import XCTest
@testable import A6000

final class CameraModeTests: XCTestCase {
    private let scalarDD = """
    <?xml version="1.0"?>
    <root xmlns="urn:schemas-upnp-org:device-1-0" xmlns:av="urn:schemas-sony-com:av">
      <device>
        <av:X_ScalarWebAPI_DeviceInfo>
          <av:X_ScalarWebAPI_ServiceList>
            <av:X_ScalarWebAPI_Service>
              <av:X_ScalarWebAPI_ServiceType>guide</av:X_ScalarWebAPI_ServiceType>
              <av:X_ScalarWebAPI_ActionList_URL>http://192.168.122.1:8080/sony</av:X_ScalarWebAPI_ActionList_URL>
            </av:X_ScalarWebAPI_Service>
            <av:X_ScalarWebAPI_Service>
              <av:X_ScalarWebAPI_ServiceType>camera</av:X_ScalarWebAPI_ServiceType>
              <av:X_ScalarWebAPI_ActionList_URL>http://192.168.122.1:8080/sony</av:X_ScalarWebAPI_ActionList_URL>
            </av:X_ScalarWebAPI_Service>
          </av:X_ScalarWebAPI_ServiceList>
        </av:X_ScalarWebAPI_DeviceInfo>
      </device>
    </root>
    """

    func testCameraEndpointFromScalarDD() {
        let url = DescriptorParser.cameraEndpoint(fromScalarDD: Data(scalarDD.utf8))
        XCTAssertEqual(url, URL(string: "http://192.168.122.1:8080/sony/camera"))
    }

    func testCameraEndpointMissing() {
        let xml = scalarDD.replacingOccurrences(of: ">camera<", with: ">system<")
        XCTAssertNil(DescriptorParser.cameraEndpoint(fromScalarDD: Data(xml.utf8)))
    }
}
