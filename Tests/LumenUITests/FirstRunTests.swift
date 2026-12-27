import XCTest
import LumenKit
@testable import LumenUI

private final class CheckPort: LightPort {
    var factor: Double? = 1
    var ready = true
    var moves: [(Bool, Double)] = []
    func check() throws { if !ready { throw LampError.sleeping } }
    func fade(up: Bool, duration: Double) throws { moves.append((up, duration)) }
}

@MainActor private final class SampleSource: EffectPreviewProvider, AdjustableEffects {
    let modes = [
        Effect(id: "source", title: "Test", icon: "circle", summary: "",
               choices: ["One", "Two"], styles: ["A", "B"], allowsDemo: true,
               accessNote: "Uses live input", demoAllowsChoices: false),
        Effect(id: "second", title: "More", icon: "circle", summary: "", accessNote: "Other input")
    ]
    var fail = false
    var onStart: (() -> Void)?
    var running = false
    var starts = [EffectOptions]()
    var stops = 0
    var preview: SampleSource?
    var share = false
    func makePreview() -> AdjustableEffects {
        if share { return self }
        let instance = SampleSource()
        preview = instance
        return instance
    }
    func start(_ id: String, options: EffectOptions, now: Double) throws {
        if fail { throw LampError.unavailable }
        onStart?()
        running = true
        starts.append(options)
    }
    func frame(now: Double) -> EffectFrame { EffectFrame(0.55, "Sample") }
    func adjust(_ options: EffectOptions, now: Double) -> Bool { true }
    func stop() { stops += 1; running = false }
}

final class FirstRunTests: XCTestCase {
    @MainActor private func isolated(_ body: (UserDefaults) -> Void) {
        let name = "Afterglow.Intro." + UUID().uuidString
        let prefs = UserDefaults(suiteName: name)!
        defer { prefs.removePersistentDomain(forName: name) }
        body(prefs)
    }

    @MainActor func testReadOnlyProbeAndOneBoundedCyclePreserveSettings() async {
        isolated { prefs in
            let port = CheckPort()
            var now = 10.0
            prefs.set(0.4, forKey: "intensity")
            prefs.set(10.0, forKey: "cycle")
            let model = PanelModel(extras: nil, preview: false, defaults: prefs, uptime: { now }, openLight: { port })
            model.togglePower()
            XCTAssertTrue(port.moves.isEmpty)
            XCTAssertEqual(model.mode, "system")
            XCTAssertFalse(model.offersPreviews)
            model.startLightCheck()
            XCTAssertEqual(model.lightCheck, .running)
            now += 2.5
            model.tick()
            XCTAssertTrue(port.moves.contains { !$0.0 && $0.1 < 120 })
            XCTAssertEqual(model.progress, 0.5, accuracy: 0.001)
            XCTAssertFalse(model.toggleFromControlCenter())
            model.togglePower()
            XCTAssertEqual(model.mode, "breathe")
            now += 2.5
            model.tick()
            XCTAssertEqual(model.lightCheck, .complete)
            XCTAssertEqual(model.mode, "system")
            XCTAssertEqual(port.moves.last?.1, 0.28)
            let n = port.moves.count
            model.tick()
            XCTAssertEqual(n, port.moves.count)
            XCTAssertFalse(prefs.bool(forKey: "welcomeSeen"))
            XCTAssertEqual(prefs.double(forKey: "cycle"), 10)
            XCTAssertEqual(prefs.double(forKey: "intensity"), 0.4)
            model.dismissWelcome()
            XCTAssertTrue(prefs.bool(forKey: "welcomeSeen"))
        }
    }

    @MainActor func testBusyAndInvalidReadingsOnlyOfferSimulation() async {
        for value: Double? in [nil, .nan, 1.1, 0.96] {
            let port = CheckPort()
            port.factor = value
            var now = 1.0
            let model = PanelModel(extras: nil, preview: false, save: false, uptime: { now }, openLight: { port })
            model.page = .welcome
            XCTAssertTrue(model.simulated)
            let error = model.problem
            XCTAssertNotNil(error)
            model.startLightCheck()
            now += 2.5
            model.tick()
            XCTAssertEqual(model.level, 0.04, accuracy: 0.001)
            now += 2.5
            model.tick()
            XCTAssertEqual(model.lightCheck, .complete)
            XCTAssertEqual(model.problem, error)
            port.factor = 1
            model.retry()
            XCTAssertFalse(model.simulated)
            XCTAssertEqual(model.lightCheck, .idle)
            XCTAssertTrue(port.moves.isEmpty)
        }
    }

    @MainActor func testDeviceCanBecomeBusyAfterWelcome() async {
        let port = CheckPort()
        let model = PanelModel(extras: nil, preview: false, save: false, openLight: { port })
        model.page = .welcome
        port.factor = 0.70
        model.startLightCheck()
        XCTAssertEqual(model.lightCheck, .idle)
        XCTAssertEqual(model.mode, "system")
        XCTAssertTrue(model.simulated)
        XCTAssertEqual(model.problem, PanelModel.message(LampError.busy))
        XCTAssertTrue(port.moves.isEmpty)
    }

    @MainActor func testCheckStopsOnPanelExitSleepAndBack() async {
        for action in ["close", "sleep", "guide", "dismiss", "gallery", "stop"] {
            let port = CheckPort()
            let model = PanelModel(extras: SampleSource(), preview: false, save: false, openLight: { port })
            model.page = action == "guide" ? .guide : .welcome
            model.startLightCheck()
            switch action {
            case "close": model.panelClosed()
            case "sleep": model.sleep(); model.wake()
            case "gallery": model.openGallery(); model.closeGallery()
            case "stop": model.stopLightCheck()
            default: model.dismissWelcome()
            }
            XCTAssertEqual(model.mode, "system", action)
            XCTAssertEqual(model.lightCheck, .idle, action)
            XCTAssertEqual(port.moves.filter { $0.0 && $0.1 == 0.28 }.count, 1, action)
            if action == "guide" { XCTAssertEqual(model.page, .settings) }
            if action == "dismiss" { XCTAssertEqual(model.page, .controls) }
        }
    }

    @MainActor func testFailedReleaseDoesNotClaimSuccess() async {
        let port = CheckPort()
        var now = 2.0
        let model = PanelModel(extras: nil, preview: false, save: false, uptime: { now }, openLight: { port })
        model.page = .guide
        model.startLightCheck()
        port.ready = false
        now += 5
        model.tick()
        XCTAssertEqual(model.mode, "system")
        XCTAssertEqual(model.lightCheck, .idle)
        XCTAssertEqual(model.problem, PanelModel.message(LampError.sleeping))
        XCTAssertTrue(model.simulated)
        XCTAssertTrue(port.moves.isEmpty)
    }

    @MainActor func testInactiveGuideDoesNotReplaceALiveEffect() async {
        let port = CheckPort()
        let model = PanelModel(extras: nil, preview: false, save: false, openLight: { port })
        model.select("steady")
        model.page = .guide
        model.startLightCheck()
        model.panelClosed()
        XCTAssertEqual(model.lightCheck, .idle)
        XCTAssertEqual(model.mode, "steady")
        model.sleep()
    }

    @MainActor func testPreviewOnlyPlayerUsesSeparateProviderAndFixedDeadline() async {
        isolated { prefs in
            var now = 1.0
            let port = CheckPort()
            let source = SampleSource()
            let model = PanelModel(extras: source, preview: false, defaults: prefs, uptime: { now }, openLight: { port })
            model.openGallery(startingWith: source.modes[0])
            guard let player = model.player else { return XCTFail("Gallery did not open") }
            XCTAssertEqual(model.page, .gallery)
            XCTAssertTrue(player.manualPreview)
            XCTAssertTrue(player.simulated)
            XCTAssertEqual(source.preview?.starts, [.init(demo: true)])
            player.adjust(choice: 1, style: 1)
            XCTAssertEqual(player.options, .init(style: 1, demo: true))
            XCTAssertNil(prefs.object(forKey: "style.source"))
            XCTAssertFalse(model.toggleFromControlCenter())
            model.togglePower()
            now += 6
            player.tick()
            XCTAssertEqual(player.progress, 0.5)
            now += 6
            player.tick()
            XCTAssertEqual(player.mode, "system")
            model.panelClosed()
            XCTAssertNil(model.player)
            XCTAssertEqual(model.page, .welcome)
            XCTAssertFalse(prefs.bool(forKey: "welcomeSeen"))
            XCTAssertTrue(port.moves.isEmpty)
            XCTAssertTrue(source.starts.isEmpty)
        }
    }

    @MainActor func testGalleryDoesNotDisturbAnExistingSessionOrReuseItsProvider() async {
        let source = SampleSource()
        let port = CheckPort()
        let model = PanelModel(extras: source, preview: false, save: false, openLight: { port })
        model.select("source")
        model.confirmAccess()
        let before = source.stops
        let writes = port.moves.count
        source.share = true
        model.openGallery()
        XCTAssertNil(model.player)
        source.share = false
        model.openGallery(startingWith: source.modes[0])
        model.closeGallery()
        XCTAssertEqual(model.mode, "source")
        XCTAssertEqual(before, source.stops)
        XCTAssertEqual(writes, port.moves.count)
        XCTAssertEqual(source.starts, [.init()])
        model.sleep()
    }

    @MainActor func testLiveAccessCanBePreviewedOrCancelledWithoutConsent() async {
        isolated { prefs in
            let source = SampleSource()
            let port = CheckPort()
            let model = PanelModel(extras: source, preview: false, defaults: prefs, openLight: { port })
            model.dismissWelcome()
            model.select("source")
            XCTAssertEqual(model.page, .access)
            XCTAssertFalse(model.toggleFromControlCenter())
            model.openGallery(startingWith: source.modes[0])
            model.closeGallery()
            XCTAssertEqual(model.page, .access)
            model.cancelAccess()
            model.confirmAccess()
            model.select("source")
            model.openGallery(startingWith: source.modes[0])
            model.panelClosed()
            XCTAssertEqual(model.page, .controls)
            XCTAssertNil(model.pendingEffect)
            XCTAssertNil(model.player)
            XCTAssertTrue(source.starts.isEmpty)
            XCTAssertTrue(port.moves.isEmpty)
            XCTAssertFalse(prefs.bool(forKey: "liveAccess.v1.source"))
        }
    }

    @MainActor func testOnlySuccessfulLiveStartIsRememberedPerEffect() async {
        isolated { prefs in
            let source = SampleSource()
            let model = PanelModel(extras: source, preview: false, defaults: prefs, openLight: { CheckPort() })
            model.dismissWelcome()
            source.fail = true
            model.select("source")
            model.confirmAccess()
            XCTAssertEqual(model.mode, "system")
            XCTAssertFalse(prefs.bool(forKey: "liveAccess.v1.source"))
            source.fail = false
            model.select("source")
            XCTAssertEqual(model.page, .access)
            model.confirmAccess()
            XCTAssertTrue(prefs.bool(forKey: "liveAccess.v1.source"))
            model.sleep()
            let next = PanelModel(extras: source, preview: false, defaults: prefs, openLight: { CheckPort() })
            XCTAssertEqual(next.mode, "system")
            next.select("source")
            XCTAssertEqual(next.mode, "source")
            next.select("second")
            XCTAssertEqual(next.page, .access)
            XCTAssertEqual(source.starts, [.init(), .init()])
            next.sleep()
            next.confirmAccess()
            XCTAssertEqual(next.mode, "system")
        }
    }

    @MainActor func testExplicitPreviewNeverStartsLiveOnlyProvider() async {
        let source = SampleSource()
        let model = PanelModel(extras: source, preview: true, save: false)
        model.select("second")
        XCTAssertEqual(model.mode, "system")
        XCTAssertTrue(source.starts.isEmpty)
        model.select("source")
        XCTAssertEqual(source.starts, [.init(demo: true)])
        model.sleep()
    }

    @MainActor func testSleepDuringPermissionDialogDiscardsALateInput() async {
        let source = SampleSource()
        let port = CheckPort()
        let model = PanelModel(extras: source, preview: false, save: false, openLight: { port })
        source.onStart = { [weak model] in
            XCTAssertEqual(model?.toggleFromControlCenter(), false)
            model?.sleep()
            model?.wake()
        }
        model.select("source")
        model.confirmAccess()
        XCTAssertFalse(source.running)
        XCTAssertTrue(port.moves.isEmpty)
        XCTAssertEqual(model.mode, "system")
        model.select("source")
        XCTAssertEqual(model.page, .access)
    }

    @MainActor func testWakeAfterInterruptedHandoffRetriesReadOnlyProbe() async {
        let port = CheckPort()
        let probed = expectation(description: "Probed after release")
        var opens = 0
        let model = PanelModel(extras: nil, preview: false, save: false, openLight: {
            opens += 1
            if opens == 2 { probed.fulfill() }
            return port
        })
        model.page = .welcome
        model.startLightCheck()
        let writesBeforeSleep = port.moves.count
        port.ready = false
        model.sleep()
        port.ready = true
        model.wake()
        await fulfillment(of: [probed], timeout: 2)
        XCTAssertFalse(model.simulated)
        XCTAssertNil(model.problem)
        XCTAssertEqual(port.moves.count, writesBeforeSleep)
    }
}
