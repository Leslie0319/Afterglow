import AppKit
import XCTest
@testable import LumenUI

final class HaloMarkTests: XCTestCase {
    @MainActor
    func testVectorSizes() async throws {
        let button = try XCTUnwrap(NSImage(data: Data(HaloMark.compact.utf8)))
        let header = try XCTUnwrap(NSImage(data: Data(HaloMark.header.utf8)))
        XCTAssertEqual(button.size, NSSize(width: 18, height: 18))
        XCTAssertEqual(header.size, NSSize(width: 22, height: 20))
    }

    @MainActor
    func testMenuIconIsMonochromeAndRestoredAfterBreak() async {
        let mark = HaloMark.statusIcon()
        XCTAssertEqual(mark.size, NSSize(width: 18, height: 18))
        XCTAssertTrue(mark.isTemplate)
        XCTAssertTrue(mark.isValid)
        XCTAssertEqual(mark.accessibilityDescription, "Afterglow")
        let cup = HaloMark.statusIcon(onBreak: true)
        XCTAssertTrue(cup.isTemplate)
        XCTAssertFalse(mark === cup)
        XCTAssertTrue(mark === HaloMark.statusIcon(onBreak: false))
    }
}
