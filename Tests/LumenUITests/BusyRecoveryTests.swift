import XCTest
import LumenKit
@testable import LumenUI

private final class BusyPort: LightPort {
    var factor: Double? = 0.6
    var writes = 0
    func check() throws {}
    func fade(up: Bool, duration: Double) throws { writes += 1 }
}

final class BusyRecoveryTests: XCTestCase {
    @MainActor func testIdlePanelRecoversWithoutManualRetry() async throws {
        let port = BusyPort()
        let recovered = expectation(description: "Retry reads the available light")
        let panel = PanelModel(extras: nil, preview: false, save: false, openLight: {
            if port.factor == 1 { recovered.fulfill() }
            return port
        })
        XCTAssertTrue(panel.simulated)
        port.factor = 1
        await fulfillment(of: [recovered], timeout: 3)
        XCTAssertFalse(panel.simulated)
        XCTAssertNil(panel.problem)
        XCTAssertEqual(panel.mode, "system")
        XCTAssertEqual(port.writes, 0)
    }

    @MainActor func testBusyBudgetAndFreshCheckOnReopen() {
        let harness = ProbeHarness()
        let panel = harness.makePanel()
        XCTAssertNotEqual(panel.connectionHint, panel.problem)
        panel.panelOpened()
        XCTAssertEqual(harness.opens, 1)
        for delay in [0.5, 1.5, 3.0] {
            XCTAssertEqual(harness.delays.last, delay)
            harness.runNext()
        }
        XCTAssertEqual(harness.opens, 4)
        XCTAssertTrue(harness.tasks.isEmpty)
        XCTAssertTrue(panel.simulated)
        XCTAssertEqual(panel.connectionHint, PanelModel.message(LampError.busy))
        harness.port.factor = 1
        panel.panelOpened()
        XCTAssertEqual(harness.opens, 5)
        XCTAssertFalse(panel.simulated)
        XCTAssertNil(panel.connectionHint)
        XCTAssertEqual(harness.port.writes, 0)
    }

    @MainActor func testRetryCancelsStaleWorkAndStopsAfterSuccess() {
        let harness = ProbeHarness()
        let panel = harness.makePanel()
        panel.retry()
        XCTAssertEqual(harness.opens, 2)
        XCTAssertEqual(harness.tasks.first?.isCancelled, true)
        harness.runNext()
        XCTAssertEqual(harness.opens, 2)
        harness.port.factor = 0.97
        harness.runNext()
        XCTAssertFalse(panel.simulated)
        XCTAssertTrue(harness.tasks.isEmpty)
        XCTAssertEqual(harness.port.writes, 0)
    }

    @MainActor func testPreviewAndOtherErrorsDoNotPoll() {
        let harness = ProbeHarness()
        let preview = harness.makePanel(preview: true)
        preview.panelOpened()
        preview.retry()
        XCTAssertEqual(harness.opens, 0)
        for error in [LampError.disabled, .unsupported, .unavailable, .unresponsive, .sleeping] {
            harness.failure = error
            let panel = harness.makePanel()
            let count = harness.opens
            panel.panelOpened()
            XCTAssertEqual(harness.opens, count)
            XCTAssertEqual(panel.problem, PanelModel.message(error))
            XCTAssertTrue(harness.tasks.isEmpty)
        }
        harness.failure = nil
        harness.port.factor = nil
        let invalid = harness.makePanel()
        XCTAssertTrue(invalid.simulated)
        XCTAssertTrue(harness.tasks.isEmpty)
    }

    @MainActor func testDifferentFailureStopsBusyRetries() {
        let harness = ProbeHarness()
        let panel = harness.makePanel()
        harness.failure = .disabled
        harness.runNext()
        XCTAssertEqual(panel.connectionHint, PanelModel.message(LampError.disabled))
        XCTAssertTrue(harness.tasks.isEmpty)
        XCTAssertEqual(harness.port.writes, 0)
    }

    @MainActor func testSleepCancelsAndWakeUsesFreshState() {
        let harness = ProbeHarness()
        let panel = harness.makePanel()
        panel.sleep()
        harness.port.factor = 1
        harness.runNext()
        panel.panelOpened()
        XCTAssertEqual(harness.opens, 1)
        panel.wake()
        XCTAssertFalse(panel.simulated)
        XCTAssertEqual(harness.opens, 2)
        XCTAssertEqual(harness.port.writes, 0)
    }

    @MainActor func testRecoveryNeverTurnsScreenEffectsIntoRealEffects() {
        let harness = ProbeHarness()
        let panel = harness.makePanel()
        panel.select("breathe")
        harness.port.factor = 1
        harness.runNext()
        panel.panelOpened()
        panel.tick()
        XCTAssertTrue(panel.simulated)
        XCTAssertEqual(harness.opens, 1)
        panel.select("system")
        harness.runNext()
        XCTAssertFalse(panel.simulated)
        XCTAssertEqual(panel.mode, "system")
        XCTAssertEqual(harness.port.writes, 0)
    }

    @MainActor func testCompletedScreenCheckIsNotRelabeledAsPhysical() {
        let harness = ProbeHarness()
        let panel = harness.makePanel()
        panel.page = .guide
        panel.startLightCheck()
        harness.port.factor = 1
        harness.runNext()
        XCTAssertTrue(panel.simulated)
        harness.now += 5.1
        panel.tick()
        XCTAssertEqual(panel.lightCheck, .complete)
        XCTAssertTrue(panel.simulated)
        harness.runNext()
        XCTAssertFalse(panel.simulated)
        XCTAssertEqual(panel.lightCheck, .idle)
        XCTAssertEqual(harness.port.writes, 0)
    }

    @MainActor func testFirstWriteConflictOnlyRestoresAvailability() {
        let harness = ProbeHarness()
        harness.port.factor = 1
        let panel = harness.makePanel()
        harness.port.factor = 0.7
        panel.select("steady")
        XCTAssertTrue(panel.simulated)
        XCTAssertEqual(panel.mode, "system")
        XCTAssertEqual(harness.tasks.count, 1)
        harness.port.factor = 1
        harness.runNext()
        XCTAssertFalse(panel.simulated)
        XCTAssertEqual(panel.mode, "system")
        XCTAssertEqual(harness.port.writes, 0)
    }
}

@MainActor private final class ProbeHarness {
    let port = BusyPort()
    var now = 10.0
    var opens = 0
    var failure: LampError?
    var tasks: [DispatchWorkItem] = []
    var delays: [TimeInterval] = []

    func makePanel(preview: Bool = false) -> PanelModel {
        PanelModel(extras: nil, preview: preview, save: false, uptime: { self.now },
                   enqueueProbe: { self.delays.append($0); self.tasks.append($1) },
                   openLight: {
                       self.opens += 1
                       if let failure = self.failure { throw failure }
                       return self.port
                   })
    }

    func runNext() {
        guard !tasks.isEmpty else { return XCTFail("Expected a pending read-only probe") }
        tasks.removeFirst().perform()
    }
}
