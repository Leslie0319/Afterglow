import XCTest
import LumenKit
@testable import LumenUI

private final class PortRecorder: LightPort {
    var factor: Double? = 1
    var commands = [Bool]()
    func check() throws {}
    func fade(up: Bool, duration: Double) throws { commands.append(up) }
}

@MainActor private final class SampleProvider: AdjustableEffects {
    let modes = [Effect(id: "sample", title: "Test", icon: "sun.max", summary: "",
                        choices: ["One", "Two"], styles: ["A", "B"], allowsDemo: true)]
    var options: [EffectOptions] = []
    var updates: [EffectOptions] = []
    var next = EffectFrame(0.65)

    func start(_ id: String, options: EffectOptions, now: Double) throws { self.options.append(options) }
    func adjust(_ value: EffectOptions, now: Double) -> Bool { updates.append(value); return true }
    func frame(now: Double) -> EffectFrame { next }
    func stop() {}
}

final class AdjustableTests: XCTestCase {
    @MainActor func testPreviewUsesDemoAndDemoEndsQuietly() async {
        let provider = SampleProvider()
        let model = PanelModel(extras: provider, preview: true, save: false)
        var notified = false
        model.completionChanged = { if $0 { notified = true } }
        model.select("sample")
        XCTAssertTrue(provider.options[0].demo)
        model.adjust(style: 1)
        model.adjust(choice: 1)
        model.adjust(style: 8)
        XCTAssertEqual(provider.updates.last, EffectOptions(choice: 1, style: 1, demo: true))
        XCTAssertEqual(provider.options.count, 1)
        model.togglePower()
        model.togglePower()
        XCTAssertEqual(provider.options.last, provider.updates.last)
        provider.next = EffectFrame(1, "Done", finished: true)
        model.brightness = 0.4
        XCTAssertEqual(model.mode, "system")
        XCTAssertEqual(model.caption, "Done")
        XCTAssertFalse(notified)
    }

    @MainActor func testWaitingYieldsOnceThenStopsWrites() async {
        let port = PortRecorder()
        let provider = SampleProvider()
        let model = PanelModel(extras: provider, preview: false, save: false, openLight: { port })
        model.select("sample")
        XCTAssertFalse(port.commands.isEmpty)
        provider.next = EffectFrame(1, "Waiting", automatic: true)
        model.brightness = 0.5
        XCTAssertTrue(model.showsAutomatic)
        XCTAssertEqual(model.mode, "sample")
        XCTAssertEqual(port.commands.last, true)
        let count = port.commands.count
        model.brightness = 0.8
        XCTAssertEqual(port.commands.count, count)
        model.sleep()
        XCTAssertEqual(port.commands.count, count)
        XCTAssertEqual(model.mode, "system")
    }

    @MainActor func testWaitingAtLaunchDoesNotAcquireLamp() async {
        let port = PortRecorder()
        let provider = SampleProvider()
        provider.next = EffectFrame(1, automatic: true)
        let model = PanelModel(extras: provider, preview: false, save: false, openLight: { port })
        model.select("sample")
        XCTAssertTrue(port.commands.isEmpty)
        XCTAssertTrue(model.showsAutomatic)
        provider.next = EffectFrame(0.7)
        model.brightness = 0.9
        XCTAssertFalse(model.showsAutomatic)
        XCTAssertFalse(port.commands.isEmpty)
        model.sleep()
    }

    @MainActor func testStylesPersistButDemoDoesNotAutoStart() async {
        let name = "Afterglow.Options." + UUID().uuidString
        let prefs = UserDefaults(suiteName: name)!
        defer { prefs.removePersistentDomain(forName: name) }
        let provider = SampleProvider()
        let first = PanelModel(extras: provider, preview: false, defaults: prefs, openLight: { PortRecorder() })
        first.demonstrate(provider.modes[0])
        first.adjust(choice: 1, style: 1)
        first.sleep()
        let second = PanelModel(extras: provider, preview: false, defaults: prefs, openLight: { PortRecorder() })
        XCTAssertEqual(second.mode, "system")
        second.select("sample")
        XCTAssertEqual(second.options, EffectOptions(choice: 1, style: 1, demo: false))
        second.sleep()
    }
}
