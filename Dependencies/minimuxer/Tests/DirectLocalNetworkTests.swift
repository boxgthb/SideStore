import XCTest
@testable import Minimuxer

final class DirectLocalNetworkTests: XCTestCase {
    func testDirectLocalProbeRejectsNonIPv4Endpoints() {
        XCTAssertFalse(NetworkUtils.testDirectLocalTCP(ip: "::1", port: 62_078, timeoutMs: 1))
        XCTAssertFalse(NetworkUtils.testDirectLocalTCP(ip: "192.0.2.1/24", port: 62_078, timeoutMs: 1))
        XCTAssertFalse(NetworkUtils.testDirectLocalTCP(ip: "not-an-ip", port: 62_078, timeoutMs: 1))
    }
}
