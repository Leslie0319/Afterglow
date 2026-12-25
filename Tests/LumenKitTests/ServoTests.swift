import XCTest
@testable import LumenKit

private final class MockPort: LightPort {
    var factor: Double? = 1
    var moves = [(Bool, Double)]()
    var ready = true
    func check() throws { if !ready { throw LampError.sleeping } }
    func fade(up: Bool, duration: Double) throws { moves.append((up, duration)) }
}

final class ServoTests: XCTestCase {
    func testReleaseWhenIdleDoesNotWrite() throws {
        let port = MockPort()
        let servo = LightServo(port: port)
        try servo.release()
        XCTAssertTrue(port.moves.isEmpty)
    }

    func testNoTakeoverDuringAnotherFade() {
        let port = MockPort()
        port.factor = 0.42
        let servo = LightServo(port: port)
        XCTAssertThrowsError(try servo.drive(to: 0, at: 1))
        XCTAssertFalse(servo.engaged)
        XCTAssertTrue(port.moves.isEmpty)
    }

    func testFullOffAndRelease() throws {
        let port = MockPort()
        let servo = LightServo(port: port)
        try servo.drive(to: 0, at: 1)
        XCTAssertEqual(port.moves.last?.0, false)
        port.factor = 0
        try servo.drive(to: 0, at: 1.2)
        let n = port.moves.count
        for i in 2..<60 { try servo.drive(to: 0, at: Double(i)) }
        XCTAssertEqual(port.moves.count, n)
        try servo.release()
        XCTAssertEqual(port.moves.last?.0, true)
        XCTAssertLessThan(port.moves.last!.1, 1)
        XCTAssertFalse(servo.engaged)
    }

    func testSleepDoesNotWakeDisplay() throws {
        let port = MockPort()
        let servo = LightServo(port: port)
        try servo.drive(to: 0.4, at: 0)
        port.ready = false
        let count = port.moves.count
        XCTAssertThrowsError(try servo.drive(to: 1, at: 1))
        XCTAssertThrowsError(try servo.release())
        XCTAssertEqual(port.moves.count, count)
    }

    func testNoResponseFailsClosed() throws {
        let port = MockPort()
        let servo = LightServo(port: port)
        try servo.drive(to: 0, at: 0)
        XCTAssertThrowsError(try servo.drive(to: 0, at: 1.2)) { e in
            XCTAssertEqual(e as? LampError, .unresponsive)
        }
    }

    func testInvalidNumber() {
        let port = MockPort()
        let servo = LightServo(port: port)
        XCTAssertThrowsError(try servo.drive(to: .nan, at: 0))
        XCTAssertTrue(port.moves.isEmpty)
    }
}
