import AppKit
import SwiftUI
import LumenKit

@MainActor public enum AfterglowApp {
    public static func run(extras: ExtraEffects? = nil) {
        let app = NSApplication.shared
        let agent = Agent(extras: extras)
        app.setActivationPolicy(.accessory)
        app.delegate = agent
        withExtendedLifetime(agent) { app.run() }
    }
}

@MainActor
private final class Agent: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let extras: ExtraEffects?
    private var model: PanelModel!
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private let bus = NSWorkspace.shared.notificationCenter

    init(extras: ExtraEffects?) { self.extras = extras }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        #if DEBUG
        if let idx = args.firstIndex(of: "--render-panel"), idx + 2 < args.count {
            render(to: args[idx + 1], mode: args[idx + 2])
            NSApp.terminate(nil)
            return
        }
        #endif

        let preview = args.contains("--preview")
        if !preview {
            let siblings = ["io.github.leslie0319.Afterglow", "io.github.leslie0319.AfterglowPro"]
            let conflict = siblings.flatMap(NSRunningApplication.runningApplications(withBundleIdentifier:))
                .contains { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if conflict {
                let alert = NSAlert()
                alert.messageText = localized("余晖已在运行", "Afterglow is running")
                alert.informativeText = localized("请先从菜单栏退出另一份余晖，再打开此版本。", "Quit the other copy from the menu bar first.")
                alert.runModal()
                NSApp.terminate(nil)
                return
            }
        }
        model = PanelModel(extras: extras, preview: preview)
        let host = NSHostingController(rootView: ControlPanel(model: model))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        popover.delegate = self
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        model.completionChanged = { [weak self] done in
            let symbol = done ? "cup.and.saucer.fill" : "sun.horizon.fill"
            let text = done ? localized("休息一下吧", "Take a break") : "Afterglow"
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: text)
            image?.isTemplate = true
            self?.item.button?.image = image
        }
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "sun.horizon.fill", accessibilityDescription: "Afterglow")
            button.image?.isTemplate = true
            button.toolTip = localized("余晖 · 按住 ⌥ 点击切换灯光", "Afterglow · Option-click to toggle")
            button.target = self
            button.action = #selector(show)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            bus.addObserver(self, selector: #selector(rest), name: name, object: nil)
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            bus.addObserver(self, selector: #selector(wake), name: name, object: nil)
        }
        if args.contains("--show") { show() }
    }

    @objc private func show() {
        if NSApp.currentEvent?.modifierFlags.contains(.option) == true ||
            NSApp.currentEvent?.type == .rightMouseUp {
            model.togglePower()
        } else if popover.isShown {
            popover.performClose(nil)
        } else if let button = item.button {
            if model.mode == "system" && model.problem == nil { model.connect() }
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown && item != nil { show() }
        return true
    }

    @objc private func rest() { model.sleep() }
    @objc private func wake() { model.wake() }

    func applicationWillTerminate(_ notification: Notification) {
        bus.removeObserver(self)
        model?.sleep()
    }

    #if DEBUG
    private func render(to path: String, mode: String) {
        let sample = PanelModel(extras: extras, preview: true, save: false)
        if PanelModel.localModes.contains(where: { $0.id == mode }) {
            sample.select(mode)
        } else if let extra = extras?.modes.first(where: { $0.id == mode }) {
            // Static layout preview. Do not start an input provider.
            sample.mode = extra.id
            sample.choice = extra.defaultChoice
            sample.level = 0.64
        }
        let view = NSHostingView(rootView: ControlPanel(model: sample))
        view.appearance = NSAppearance(named: .darkAqua)
        let size = view.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.contentView = view
        view.frame = NSRect(origin: .zero, size: size)
        view.layoutSubtreeIfNeeded()
        if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
    }
    #endif
}
