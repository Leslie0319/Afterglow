import XCTest
import LumenKit
@testable import LumenUI

final class ModelTests: XCTestCase {
    func testNoControlAtLaunch() async {
        await MainActor.run {
            let model = PanelModel(extras: nil, preview: true, save: false)
            XCTAssertTrue(model.simulated)
            XCTAssertEqual(model.mode, "system")
            model.brightness = 0.35
            XCTAssertEqual(model.mode, "steady")
            XCTAssertEqual(model.level, 0.35, accuracy: 0.01)
            model.sleep()
            model.select("breathe")
            XCTAssertEqual(model.mode, "system")
            model.wake()
            XCTAssertEqual(model.mode, "system")
        }
    }

    func testLoopAndBlackout() async {
        await MainActor.run {
            let model = PanelModel(extras: nil, preview: true, save: false)
            model.select("rhythm")
            XCTAssertFalse(model.looping)
            model.tap()
            XCTAssertEqual(model.recording?.taps.count, 1)
            model.play()
            XCTAssertTrue(model.looping)
            XCTAssertEqual(model.rhythm.gaps, [1000])
            model.togglePower()
            XCTAssertEqual(model.level, 0, accuracy: 0.01)
            XCTAssertTrue(model.isOff)
            model.togglePower()
            XCTAssertTrue(model.looping)
            XCTAssertEqual(model.mode, "rhythm")
            model.play()
            XCTAssertFalse(model.looping)
            model.select("system")
        }
    }

    func testKeepPatternAfterCancel() async {
        await MainActor.run {
            let model = PanelModel(extras: nil, preview: true, save: false)
            model.select("rhythm")
            model.tap()
            model.cancelRecording()
            XCTAssertNil(model.recording)
            XCTAssertEqual(model.rhythm, .example)
            model.select("system")
        }
    }
}
