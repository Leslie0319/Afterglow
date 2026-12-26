import XCTest
@testable import LumenKit

final class EnclosureTests: XCTestCase {
    private func record(_ code: UInt8) -> Data {
        Data([1] + Array(repeating: 0, count: 11) + [code, 0, 0, 0])
    }

    func testBothFinishCodesForSupportedModels() {
        for mac in Compatibility.models {
            XCTAssertEqual(Enclosure.decode(model: mac, housing: record(1)), .silver)
            XCTAssertEqual(Enclosure.decode(model: mac, housing: record(9)), .spaceBlack)
        }
    }

    func testNoGuessWhenUnknown() {
        XCTAssertNil(Enclosure.decode(model: "Mac17,5", housing: record(1)))
        XCTAssertNil(Enclosure.decode(model: "Mac17,12", housing: record(2)))
        XCTAssertNil(Enclosure.decode(model: "Mac17,12", housing: Data([9])))
        var newer = record(1)
        newer[0] = 2
        XCTAssertNil(Enclosure.decode(model: "Mac17,12", housing: newer))
    }
}
