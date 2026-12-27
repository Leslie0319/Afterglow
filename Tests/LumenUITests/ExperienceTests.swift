import XCTest
import ServiceManagement
import LumenKit
@testable import LumenUI

private final class TestLid: LightPort {
    var factor: Double? = 1
    var fades: [Bool] = []
    func check() throws {}
    func fade(up: Bool, duration: Double) throws { fades.append(up) }
}

private final class TestService: LoginItem {
    var status = SMAppService.Status.notRegistered
    var writes = 0
    var blocked = false
    func register() throws {
        writes += 1
        if blocked { throw LampError.unavailable }
        status = .requiresApproval
    }
    func unregister() throws {
        writes += 1
        status = .notRegistered
    }
}

@MainActor private final class TestShortcuts: ShortcutRegistration {
    var attempts: [PowerShortcut] = []
    var stopped = false
    func replace(with next: PowerShortcut) -> Bool {
        attempts.append(next)
        return next != .space
    }
    func stop() { stopped = true }
}

final class ExperienceTests: XCTestCase {
    @MainActor private func isolated(_ body: (UserDefaults) -> Void) {
        let name = "Afterglow.Tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        body(defaults)
    }

    @MainActor func testWelcomeOnceAndFinishPreference() async {
        isolated { prefs in
            let port = TestLid()
            let first = PanelModel(extras: nil, preview: false, defaults: prefs, openLight: { port })
            XCTAssertEqual(first.page, .welcome)
            XCTAssertFalse(first.simulated)
            XCTAssertFalse(first.toggleFromControlCenter())
            first.dismissWelcome()
            first.showSettings()
            first.finishOverride = .silver
            let second = PanelModel(extras: nil, preview: false, defaults: prefs, openLight: { port })
            XCTAssertEqual(second.page, .controls)
            XCTAssertEqual(second.enclosure, .silver)
            second.finishOverride = .spaceBlack
            XCTAssertEqual(second.enclosure, .spaceBlack)
            second.finishOverride = nil
            XCTAssertNil(prefs.string(forKey: "finishOverride"))
            XCTAssertEqual(second.enclosure, second.detectedEnclosure ?? .spaceBlack)
            second.page = .guide
            second.dismissWelcome()
            XCTAssertEqual(second.page, .settings)
            XCTAssertTrue(port.fades.isEmpty)
        }
    }

    @MainActor func testFailedProbeAndRetryDoNotTakeOver() async {
        isolated { prefs in
            let port = TestLid()
            var available = false
            let model = PanelModel(extras: nil, preview: false, defaults: prefs, openLight: {
                guard available else { throw LampError.disabled }
                return port
            })
            XCTAssertEqual(model.page, .welcome)
            XCTAssertTrue(model.simulated)
            XCTAssertEqual(model.problem, PanelModel.message(LampError.disabled))
            model.dismissWelcome()
            XCTAssertFalse(model.toggleFromControlCenter())
            available = true
            model.retry()
            XCTAssertNil(model.problem)
            XCTAssertFalse(model.simulated)
            XCTAssertEqual(model.mode, "system")
            XCTAssertTrue(port.fades.isEmpty)
        }
    }

    @MainActor func testPreviewDoesNotRegisterOrSave() async {
        isolated { prefs in
            let model = PanelModel(extras: nil, preview: true, save: false, defaults: prefs, openLight: {
                XCTFail("Preview attempted a hardware probe")
                throw LampError.unavailable
            })
            let keys = TestShortcuts()
            let login = TestService()
            let desktop = DesktopSettings(defaults: prefs, enabled: false, service: login)
            desktop.start(keys)
            desktop.setLogin(true)
            desktop.setShortcut(.light)
            XCTAssertTrue(keys.attempts.isEmpty)
            XCTAssertEqual(login.writes, 0)
            XCTAssertFalse(model.desktop.enabled)
            XCTAssertFalse(model.toggleFromControlCenter())
            model.finishOverride = .silver
            model.brightness = 0.25
            XCTAssertNil(prefs.object(forKey: "intensity"))
            XCTAssertNil(prefs.object(forKey: "finishOverride"))
            model.select("system")
        }
    }

    @MainActor func testShortcutOptInConflictAndRestoration() async {
        isolated { prefs in
            let keys = TestShortcuts()
            let desktop = DesktopSettings(defaults: prefs, enabled: true, service: TestService())
            desktop.start(keys)
            XCTAssertTrue(keys.attempts.isEmpty)
            desktop.setShortcut(.glow)
            desktop.setShortcut(.space)
            XCTAssertEqual(desktop.shortcut, .glow)
            XCTAssertNotNil(desktop.shortcutIssue)
            desktop.stop()
            XCTAssertTrue(keys.stopped)
            let restored = DesktopSettings(defaults: prefs, enabled: true, service: TestService())
            restored.start(TestShortcuts())
            XCTAssertEqual(restored.shortcut, .glow)
            restored.setShortcut(.none)
            XCTAssertEqual(restored.shortcut, .none)
            XCTAssertNil(restored.shortcutIssue)
            XCTAssertEqual(prefs.string(forKey: "powerShortcut"), PowerShortcut.none.rawValue)
        }
    }

    @MainActor func testLoginPendingApprovalAndFailure() async {
        isolated { prefs in
            let service = TestService()
            let desktop = DesktopSettings(defaults: prefs, enabled: true, service: service)
            desktop.refresh()
            XCTAssertEqual(service.writes, 0)
            desktop.setLogin(true)
            XCTAssertEqual(desktop.login, .requiresApproval)
            service.status = .enabled
            desktop.refresh()
            XCTAssertEqual(desktop.login, .enabled)
            desktop.setLogin(false)
            XCTAssertEqual(desktop.login, .notRegistered)
            service.blocked = true
            desktop.setLogin(true)
            XCTAssertNotNil(desktop.loginIssue)
            XCTAssertEqual(desktop.login, .notRegistered)
        }
    }

    @MainActor func testControlCenterRespectsSleepAndRestoresMode() async {
        let port = TestLid()
        let model = PanelModel(extras: nil, preview: false, save: false, openLight: { port })
        model.select("breathe")
        XCTAssertTrue(model.toggleFromControlCenter())
        XCTAssertTrue(model.isOff)
        XCTAssertTrue(model.toggleFromControlCenter())
        XCTAssertEqual(model.mode, "breathe")
        model.sleep()
        let actions = port.fades.count
        XCTAssertFalse(model.toggleFromControlCenter())
        model.togglePower()
        XCTAssertEqual(port.fades.count, actions)
        XCTAssertEqual(model.mode, "system")
        model.wake()
        XCTAssertEqual(model.mode, "system")
    }

    #if compiler(>=6.4)
    @MainActor func testIntentOnlyActsThroughMainApp() async throws {
        guard #available(macOS 27, *) else { throw XCTSkip("Requires macOS 27") }
        XCTAssertEqual(ToggleLidIntent.allowedExecutionTargets, .main)
        let port = TestLid()
        let model = PanelModel(extras: nil, preview: false, save: false, openLight: { port })
        defer { ToggleLidIntent.toggle = nil; model.sleep() }
        ToggleLidIntent.toggle = { model.toggleFromControlCenter() }
        _ = try await ToggleLidIntent().perform()
        XCTAssertTrue(model.isOff)
        _ = try await ToggleLidIntent().perform()
        XCTAssertEqual(model.mode, "system")
        XCTAssertEqual(port.fades.last, true)
        ToggleLidIntent.toggle = nil
        do {
            _ = try await ToggleLidIntent().perform()
            XCTFail("Intent reported success without the host")
        } catch { XCTAssertFalse(error.localizedDescription.isEmpty) }
    }
    #endif
}
