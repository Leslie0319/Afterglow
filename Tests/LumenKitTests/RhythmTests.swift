import XCTest
@testable import LumenKit

final class RhythmTests: XCTestCase {
    func testRoundTrip() {
        for n in 1...16 {
            let r = Rhythm(gaps: (0..<n).map { 400 + 60 * $0 })!
            XCTAssertEqual(Rhythm(code: " " + r.code + "\n"), r)
        }
    }

    func testInvalidData() {
        let invalid = ["", "AG1/", "AG1/0", "AG1/0399", "AG1/100-", "AG1/4001",
                       "AG1/400--500", "AG2/400", "AG1/-400", "AG1/500.0", "AG1/５００",
                       "AG1/400x", "AG1/" + String(repeating: "500-", count: 16) + "500",
                       "https://example.com/AG1/444", String(repeating: "9", count: 1024)]
        for bad in invalid { XCTAssertNil(Rhythm(code: bad), bad) }
    }

    func testRecorder() {
        var take = TapRecorder()
        XCTAssertNil(take.finish())
        XCTAssertTrue(take.tap(at: 1))
        XCTAssertFalse(take.tap(at: 1.1))
        XCTAssertEqual(take.finish()?.gaps, [1000])
        XCTAssertTrue(take.tap(at: 1.5))
        XCTAssertTrue(take.tap(at: 2.3))
        XCTAssertEqual(take.finish(at: 2.75)?.gaps, [500, 800, 450])
        XCTAssertEqual(take.finish()?.gaps, [500, 800, 800])
        for i in 3..<16 { XCTAssertTrue(take.tap(at: Double(i))) }
        XCTAssertTrue(take.full)
        XCTAssertFalse(take.tap(at: 20))
    }

    func testCycle() {
        let r = Rhythm(gaps: [500, 750, 500])!
        XCTAssertEqual(r.length, 1.75)
        XCTAssertEqual(r.light(at: 0), 1)
        XCTAssertEqual(r.light(at: 0.49), 0)
        XCTAssertEqual(r.beat(at: 1.3).index, 2)
        XCTAssertEqual(r.light(at: 1.75), 1)
        XCTAssertEqual(r.beat(at: 2.25).index, 1)
    }

    func testBreathe() {
        XCTAssertEqual(Curves.breathe(time: 0, period: 6), 1, accuracy: 0.001)
        XCTAssertEqual(Curves.breathe(time: 3, period: 6), 0.04, accuracy: 0.001)
        XCTAssertEqual(Curves.breathe(time: 6, period: 6), 1, accuracy: 0.001)
    }
}
