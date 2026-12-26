import AppKit
import Carbon.HIToolbox
import LumenKit
import ServiceManagement
import SwiftUI

enum PowerShortcut: String, CaseIterable {
    case none, light, glow, space

    var title: String {
        switch self {
        case .none: return localized("关闭", "Off")
        case .light: return "⌃ ⌥ ⌘ L"
        case .glow: return "⌃ ⌥ ⌘ G"
        case .space: return "⌃ ⌥ ⌘ " + localized("空格", "Space")
        }
    }

    var key: UInt32? {
        switch self {
        case .none: return nil
        case .light: return UInt32(kVK_ANSI_L)
        case .glow: return UInt32(kVK_ANSI_G)
        case .space: return UInt32(kVK_Space)
        }
    }
}

@MainActor
protocol ShortcutRegistration: AnyObject {
    func replace(with next: PowerShortcut) -> Bool
    func stop()
}

/// Subscribe to the release of a single chord to avoid repeats when held.
/// No event tap, keyboard event monitor or accessibility permission.
@MainActor
final class PowerHotKey: ShortcutRegistration {
    private static let signature: OSType = 0x41474C57  // AGLW
    private var handler: EventHandlerRef?
    private var registration: EventHotKeyRef?
    private var selected = PowerShortcut.none
    private let action: () -> Void

    init(action: @escaping () -> Void) { self.action = action }

    func replace(with next: PowerShortcut) -> Bool {
        guard next != selected else { return true }
        guard let key = next.key else { stop(); return true }
        if handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
            let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                               EventParamType(typeEventHotKeyID), nil,
                                               MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard status == noErr else { return status }
                return MainActor.assumeIsolated {
                    let instance = Unmanaged<PowerHotKey>.fromOpaque(context).takeUnretainedValue()
                    guard id.signature == PowerHotKey.signature, id.id == instance.selected.key else {
                        return OSStatus(eventNotHandledErr)
                    }
                    instance.action()
                    return noErr
                }
            }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
            guard result == noErr else { return false }
        }
        // Keep the old shortcut working if a different app owns the new one.
        var candidate: EventHotKeyRef?
        let status = RegisterEventHotKey(key, UInt32(controlKey | optionKey | cmdKey),
                                         EventHotKeyID(signature: Self.signature, id: key),
                                         GetApplicationEventTarget(), UInt32(kEventHotKeyExclusive), &candidate)
        guard status == noErr, let candidate else {
            if registration == nil { stop() }
            return false
        }
        if let registration { UnregisterEventHotKey(registration) }
        registration = candidate
        selected = next
        return true
    }

    func stop() {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registration = nil
        handler = nil
        selected = .none
    }
}

protocol LoginItem {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItem {}

@MainActor
final class DesktopSettings: ObservableObject {
    private let defaults: UserDefaults
    private let service: LoginItem
    let enabled: Bool
    var hasControl: Bool {
        guard #available(macOS 27, *) else { return false }
        #if DEBUG
        if CommandLine.arguments.contains("--render-panel") { return true }
        #endif
        guard let url = Bundle.main.builtInPlugInsURL?.appendingPathComponent("AfterglowControls.appex") else {
            return false
        }
        return FileManager.default.fileExists(atPath: url.path)
    }
    @Published private(set) var shortcut: PowerShortcut = .none
    @Published private(set) var shortcutIssue: String?
    @Published private(set) var login: SMAppService.Status = .notRegistered
    @Published private(set) var loginIssue: String?
    private var registration: ShortcutRegistration?

    init(defaults: UserDefaults, enabled: Bool, service: LoginItem = SMAppService.mainApp) {
        self.defaults = defaults
        self.enabled = enabled
        self.service = service
    }

    func start(_ registration: ShortcutRegistration) {
        guard enabled else { return }
        self.registration = registration
        if let raw = defaults.string(forKey: "powerShortcut"), let choice = PowerShortcut(rawValue: raw) {
            setShortcut(choice)
            if shortcutIssue != nil { defaults.removeObject(forKey: "powerShortcut") }
        }
    }

    func stop() {
        registration?.stop()
        registration = nil
    }

    func setShortcut(_ next: PowerShortcut) {
        guard enabled, let registration else { return }
        guard registration.replace(with: next) else {
            shortcutIssue = localized("无法注册这个组合键，请换一个。", "Shortcut unavailable. Try a different combination.")
            return
        }
        shortcutIssue = nil
        shortcut = next
        defaults.set(next.rawValue, forKey: "powerShortcut")
    }

    func refresh() {
        guard enabled else { return }
        let status = service.status
        if status != login { loginIssue = nil }
        login = status
    }

    func setLogin(_ on: Bool) {
        guard enabled else { return }
        loginIssue = nil
        do {
            if on { try service.register() }
            else { try service.unregister() }
        } catch {
            loginIssue = localized("更改失败。请将余晖移至「应用程序」后重试。", "Couldn’t update login. Move the app to Applications and retry.")
        }
        refresh()
    }

    func openLoginSettings() {
        guard enabled else { return }
        SMAppService.openSystemSettingsLoginItems()
    }
}
