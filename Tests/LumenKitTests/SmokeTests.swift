import XCTest
@testable import LumenKit
final class SmokeTests: XCTestCase {
    func testGate() {
        XCTAssertTrue(Compatibility.models.contains("Mac17,12"))
        XCTAssertFalse(Compatibility.models.contains("Mac17,8"))
    }
}
