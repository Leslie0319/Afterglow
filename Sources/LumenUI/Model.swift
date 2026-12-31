import AppKit
import SwiftUI
import LumenKit

enum PanelPage { case controls, welcome, settings, guide, gallery, access }
enum LightCheck { case idle, running, complete }

@MainActor
final class PanelModel: ObservableObject {
    static let localModes = [
        Effect(id: "steady", title: localized("常亮", "Steady"), icon: "sun.max", summary: ""),
        Effect(id: "breathe", title: localized("呼吸", "Breathe"), icon: "wind", summary: ""),
        Effect(id: "rhythm", title: localized("自编节奏", "Rhythm"), icon: "waveform", summary: "")
    ]

    @Published var page: PanelPage
    @Published private(set) var lightCheck: LightCheck = .idle
    @Published private(set) var progress = 0.0
    private(set) var player: PanelModel?
    private var galleryOrigin = PanelPage.controls
    private(set) var pendingEffect: Effect?
    private var accepted = Set<String>()
    var offersPreviews: Bool {
        extras is EffectPreviewProvider && extras?.modes.contains(where: { $0.allowsDemo }) == true
    }
    @Published var mode = "system"
    @Published var finishOverride: Enclosure? {
        didSet {
            if save { defaults.set(finishOverride?.rawValue, forKey: "finishOverride") }
        }
    }
    let identifier: String
    let detectedEnclosure: Enclosure?
    var enclosure: Enclosure { finishOverride ?? detectedEnclosure ?? .spaceBlack }
    var deviceDescription: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let name: String
        switch identifier {
        case "Mac17,10", "Mac17,12": name = "MacBook Pro 16″"
        case "Mac17,11", "Mac17,13": name = "MacBook Pro 14″"
        default: name = identifier
        }
        return "\(name)  ·  macOS \(version.majorVersion).\(version.minorVersion)"
    }
    private let defaults: UserDefaults
    let desktop: DesktopSettings
    var completionChanged: ((Bool) -> Void)?
    @Published var brightness: Double {
        didSet {
            if save { defaults.set(brightness, forKey: "intensity") }
            if mode == "system" || mode == "off" { select("steady") }
            else { animate() }
        }
    }
    @Published var period: Double {
        didSet { if save { defaults.set(period, forKey: "cycle") } }
    }
    @Published var level: Double = 1
    @Published var caption = ""
    @Published var problem: String?
    @Published var rhythm: Rhythm
    @Published var recording: TapRecorder?
    @Published var looping = false
    @Published var beat: Int?
    @Published var hint = ""
    @Published var options = EffectOptions()
    @Published var waitingForInput = false
    var showsAutomatic: Bool { mode == "system" || waitingForInput }
    @Published var simulated = false
    let extras: ExtraEffects?
    let save: Bool
    let manualPreview: Bool
    private var began = 0.0
    private var readyAt = 0.0
    private var lastMode = "system"
    private var lastOptions: EffectOptions?
    private var resumeLoop = false
    private var driver: LightServo?
    private let openLight: () throws -> LightPort
    private var timer: Timer?
    private enum BusyState { case clear, retrying, waiting }
    @Published private var busyState: BusyState = .clear
    private static let retryDelays: [TimeInterval] = [0.5, 1.5, 3.0]
    private let enqueueProbe: (TimeInterval, DispatchWorkItem) -> Void
    private var pendingProbe: DispatchWorkItem?

    var connectionHint: String? {
        guard busyState == .retrying else { return problem }
        return localized("背盖灯正忙，正在自动重试…", "Lid light busy. Retrying…")
    }
    private var startingInput = false
    private var hintUntil = 0.0
    private let uptime: () -> Double
    private var clock: Double { uptime() }
    private var suspended = false

    init(extras: ExtraEffects?, preview: Bool, save: Bool = true, defaults: UserDefaults = .standard,
         uptime: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime },
         enqueueProbe: @escaping (TimeInterval, DispatchWorkItem) -> Void = { delay, task in
             DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: task)
         },
         openLight: @escaping () throws -> LightPort = { try LidLight() }) {
        self.extras = extras
        self.uptime = uptime
        self.save = save
        manualPreview = preview
        self.defaults = defaults
        self.enqueueProbe = enqueueProbe
        self.openLight = openLight
        identifier = Compatibility.identifier
        detectedEnclosure = Enclosure.detect(model: identifier)
        finishOverride = save ? defaults.string(forKey: "finishOverride").flatMap(Enclosure.init(rawValue:)) : nil
        page = !preview && save && !defaults.bool(forKey: "welcomeSeen") ? .welcome : .controls
        desktop = DesktopSettings(defaults: defaults, enabled: !preview)
        brightness = save ? min(1, max(0.1, defaults.object(forKey: "intensity") as? Double ?? 0.8)) : 0.8
        period = save ? min(12, max(2, defaults.object(forKey: "cycle") as? Double ?? 5)) : 5
        rhythm = (save ? defaults.string(forKey: "pattern").flatMap(Rhythm.init(code:)) : nil) ?? .example
        connect()
        (extras as? ResponsiveEffects)?.requestFrame = { [weak self] in
            guard let self, self.waitingForInput, !self.suspended, self.effect != nil else { return }
            self.tick()
        }
    }

    func dismissWelcome() {
        stopLightCheck()
        lightCheck = .idle
        if page == .guide { showSettings(); return }
        guard page == .welcome else { return }
        if save && !manualPreview { defaults.set(true, forKey: "welcomeSeen") }
        page = .controls
    }

    func showSettings() {
        desktop.refresh()
        page = .settings
    }

    func retry() {
        if mode != "system" { select("system") }
        lightCheck = .idle
        connect()
    }

    func startLightCheck() {
        guard page == .welcome || page == .guide, mode == "system", !suspended else { return }
        // One gentle dip and return. Keep saved brightness, period and rhythm untouched.
        cancelProbe()
        progress = 0
        lightCheck = .running
        mode = "breathe"
        began = clock
        animate()
    }

    func stopLightCheck() {
        if lightCheck == .running { select("system") }
    }

    func openGallery(startingWith item: Effect? = nil) {
        guard offersPreviews, !suspended, page != .gallery,
              let source = extras as? EffectPreviewProvider else { return }
        let isolated = source.makePreview()
        guard isolated !== source else { return }
        stopLightCheck()
        let preview = PanelModel(extras: isolated, preview: true, save: false, uptime: uptime)
        preview.finishOverride = enclosure
        galleryOrigin = page
        player = preview
        page = .gallery
        if let item { preview.demonstrate(item) }
    }

    func closeGallery() {
        guard page == .gallery else { return }
        player?.sleep()
        player = nil
        page = galleryOrigin
    }

    func cancelAccess() {
        guard page == .access else { return }
        pendingEffect = nil
        page = .controls
    }

    func confirmAccess() {
        guard let item = pendingEffect, page == .access, !suspended else { return }
        cancelAccess()
        start(item.id, parameters: nil)
        // A cancelled activation or failed input setup is not a successful opt-in.
        guard mode == item.id, !options.demo else { return }
        accepted.insert(item.id)
        if save { defaults.set(true, forKey: "liveAccess.v1." + item.id) }
    }

    func panelClosed() {
        closeGallery()
        cancelAccess()
        stopLightCheck()
    }

    var effect: Effect? { extras?.modes.first { $0.id == mode } }
    var title: String {
        if mode == "system" { return localized("跟随系统", "Automatic") }
        if mode == "off" { return localized("已熄灭", "Light off") }
        return (Self.localModes + (extras?.modes ?? [])).first { $0.id == mode }?.title ?? ""
    }
    var isOff: Bool { mode == "off" }
    var hasExtras: Bool { extras != nil }

    func panelOpened() {
        // Recheck even after a previous busy window expired. Opening the panel
        // must not multiply in-flight retries or clear unrelated errors.
        guard pendingProbe == nil, problem == nil || busyState == .waiting else { return }
        connect()
    }

    private func cancelProbe() {
        guard let pendingProbe else { return }
        pendingProbe.cancel()
        self.pendingProbe = nil
        if busyState == .retrying { busyState = .waiting }
    }

    private func scheduleProbe(after delay: TimeInterval, attempt: Int) {
        let task = DispatchWorkItem { [weak self] in
            self?.pendingProbe = nil
            self?.connect(attempt: attempt)
        }
        pendingProbe = task
        enqueueProbe(delay, task)
    }

    private func connect(attempt: Int = 0) {
        guard mode == "system", !suspended else { return }
        cancelProbe()
        // A release fade is not a busy attempt. Never probe until it settles.
        let delay = readyAt - clock
        if delay > 0 {
            scheduleProbe(after: delay, attempt: attempt)
            return
        }
        if manualPreview { simulated = true; return }
        do {
            let port = try openLight()
            level = try LightServo.availableLevel(port.factor)
            // A completed screen preview must never be reported as a lid test.
            if simulated { lightCheck = .idle }
            driver = LightServo(port: port)
            busyState = .clear
            simulated = false
            problem = nil
        } catch {
            handleProbeFailure(error, attempt: attempt)
        }
    }

    private func handleProbeFailure(_ error: Error, attempt: Int) {
        cancelProbe()
        driver = nil
        simulated = true
        lightCheck = .idle
        problem = Self.message(error)
        guard error as? LampError == .busy, !manualPreview, !suspended else {
            busyState = .clear
            return
        }
        scheduleBusyRetry(attempt: attempt)
    }

    private func scheduleBusyRetry(attempt: Int) {
        guard Self.retryDelays.indices.contains(attempt) else {
            busyState = .waiting
            return
        }
        busyState = .retrying
        scheduleProbe(after: Self.retryDelays[attempt], attempt: attempt + 1)
    }

    static func message(_ error: Error) -> String {
        switch error as? LampError {
        case .unsupported: return localized("仅预览 · 实灯需要 PROLED XDR 和 macOS 27。", "Preview only · Requires PROLED XDR and macOS 27.")
        case .disabled: return localized("系统已禁用背盖灯，当前仅预览。", "Logo disabled by macOS. Preview only.")
        case .sleeping: return localized("请打开并唤醒内置屏幕后重试。", "Open and wake the built-in display, then retry.")
        case .busy: return localized("背盖灯正忙。请稍后重试或退出其他控灯工具。", "Light busy. Retry later or close other light tools.")
        case .unresponsive: return localized("背盖灯未响应，已停止控制。", "No light response. Control stopped.")
        case .unavailable: return localized("无法访问背盖灯，当前仅预览。", "Light unavailable. Preview only.")
        case nil: return error.localizedDescription
        }
    }

    private var canToggle: Bool {
        !suspended && !startingInput && lightCheck != .running &&
            page != .welcome && page != .gallery && page != .access
    }

    func togglePower() {
        guard canToggle else { return }
        if isOff {
            select(lastMode, parameters: lastOptions)
            if mode == "rhythm" && resumeLoop { play() }
        }
        else {
            lastMode = mode
            lastOptions = effect == nil ? nil : options
            resumeLoop = looping
            select("off")
        }
    }

    func toggleFromControlCenter() -> Bool {
        guard canToggle, !manualPreview else { return false }
        if mode == "system" { connect() }
        guard !simulated else { return false }
        togglePower()
        return !simulated && problem == nil
    }

    private func preferredOptions(for effect: Effect) -> EffectOptions {
        var value = EffectOptions(choice: effect.defaultChoice, style: effect.defaultStyle)
        if save && !effect.styles.isEmpty {
            if let index = defaults.object(forKey: "style." + effect.id) as? Int,
               effect.styles.indices.contains(index) { value.style = index }
            if let index = defaults.object(forKey: "option." + effect.id) as? Int,
               effect.choices.indices.contains(index) { value.choice = index }
        }
        return value
    }

    func adjust(choice: Int? = nil, style: Int? = nil) {
        guard let effect, !suspended else { return }
        var next = options
        if let choice, effect.choices.indices.contains(choice), !next.demo || effect.demoAllowsChoices { next.choice = choice }
        if let style, effect.styles.indices.contains(style) { next.style = style }
        guard next != options else { return }
        if (extras as? AdjustableEffects)?.adjust(next, now: clock) == true {
            options = next
            if waitingForInput { tick() }
        } else {
            select(effect.id, parameters: next)
        }
        if save && !effect.styles.isEmpty && mode == effect.id {
            defaults.set(next.style, forKey: "style." + effect.id)
            if !effect.choices.isEmpty { defaults.set(next.choice, forKey: "option." + effect.id) }
        }
    }

    func demonstrate(_ effect: Effect) {
        guard effect.allowsDemo else { return }
        var value = mode == effect.id ? options : preferredOptions(for: effect)
        value.demo = true
        select(effect.id, parameters: value)
    }

    func select(_ id: String, parameters: EffectOptions? = nil) {
        guard (!suspended && !startingInput) || id == "system" else { return }
        if let item = extras?.modes.first(where: { $0.id == id }), item.accessNote != nil,
           !manualPreview, parameters?.demo != true, !accepted.contains(id),
           !(save && defaults.bool(forKey: "liveAccess.v1." + id)) {
            pendingEffect = item
            page = .access
            return
        }
        start(id, parameters: parameters)
    }

    private func start(_ id: String, parameters: EffectOptions?) {
        cancelProbe()
        lightCheck = .idle
        progress = 0
        timer?.invalidate()
        extras?.stop()
        completionChanged?(false)
        if !simulated { problem = nil }
        mode = id
        waitingForInput = false
        caption = ""
        recording = nil
        looping = false
        beat = nil
        hint = ""
        began = clock
        if id == "system" {
            if driver?.engaged == true {
                do { try driver?.release() }
                catch {
                    driver = nil
                    simulated = true
                    problem = Self.message(error)
                }
                readyAt = clock + 0.35
            }
            level = 1
            // A screen-only session pauses retries. Resume checks after it
            // ends, never in the middle of an effect or during sleep.
            if busyState == .waiting && !suspended {
                scheduleBusyRetry(attempt: 0)
            } else if !simulated && problem == nil {
                connect()
            }
            return
        }
        if let effect {
            var value = parameters ?? preferredOptions(for: effect)
            if manualPreview {
                guard effect.allowsDemo else { select("system"); return }
                value.demo = true
            }
            options = value
            // A permission dialog can run a nested event loop. Sleep or a
            // session switch must win over a provider that returns later.
            startingInput = true
            defer { startingInput = false }
            do {
                if let adjustable = extras as? AdjustableEffects {
                    try adjustable.start(id, options: value, now: clock)
                } else {
                    guard !value.demo else { throw LampError.unavailable }
                    try extras?.start(id, choice: value.choice, now: clock)
                }
            } catch {
                guard !suspended, mode == id else { extras?.stop(); return }
                select("system")
                problem = Self.message(error)
                return
            }
            guard !suspended, mode == id else { extras?.stop(); return }
        }
        animate()
    }

    func sleep() {
        suspended = true
        panelClosed()
        select("system")
    }
    func wake() {
        suspended = false
        connect()
    }

    private func animate() {
        guard mode != "system" else { return }
        schedule(1.0 / 30)
        tick()
    }
    private func schedule(_ interval: Double) {
        if let timer, timer.isValid, abs(timer.timeInterval - interval) < 0.001 { return }
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = interval * 0.12
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func tick() {
        let now = clock
        let elapsed = max(0, now - began)
        if !hint.isEmpty && now > hintUntil { hint = "" }
        let value: Double
        var idle = false
        switch mode {
        case "system": return
        case "off": value = 0; idle = true
        case "steady": value = 1; idle = true
        case "breathe" where lightCheck == .running:
            if elapsed >= 5 {
                let preview = simulated
                stopLightCheck()
                if preview || !simulated { lightCheck = .complete }
                return
            }
            progress = elapsed / 5
            value = Curves.breathe(time: elapsed, period: 5)
        case "breathe": value = Curves.breathe(time: elapsed, period: period)
        case "rhythm":
            if let recording, let last = recording.taps.last {
                if now - last > 4 { finishRecord(automatic: true); return }
                value = Curves.pulse(age: now - last)
            } else if looping {
                let next = rhythm.beat(at: elapsed).index
                if beat != next { beat = next }
                value = rhythm.light(at: elapsed)
            } else { value = 0; idle = hint.isEmpty }
        default:
            if options.demo {
                if elapsed >= 12 {
                    select("system")
                    caption = localized("演示结束", "Demo complete")
                    return
                }
                progress = elapsed / 12
            }
            guard let frame = extras?.frame(now: now) else { select("system"); return }
            if frame.finished {
                let notify = !options.demo
                select("system")
                caption = frame.caption
                if notify { completionChanged?(true) }
                return
            }
            if frame.caption != caption { caption = frame.caption }
            if frame.automatic {
                if !waitingForInput {
                    if driver?.engaged == true {
                        do { try driver?.release() }
                        catch { select("system"); problem = Self.message(error); return }
                        readyAt = clock + 0.35
                    }
                    waitingForInput = true
                    level = 1
                }
                schedule(options.demo ? 0.1 : 2)
                return
            }
            if waitingForInput {
                waitingForInput = false
                schedule(1.0 / 30)
            }
            value = frame.level
        }
        let target = max(0, min(1, value * (lightCheck == .running ? 1 : brightness)))
        if now < readyAt { return }
        do {
            try driver?.drive(to: target, at: now)
            let shown = driver?.level ?? target
            if abs(shown - level) >= 0.003 || (shown == 0 && level != 0) { level = shown }
            if idle && (driver?.settled ?? true) { schedule(0.75) }
        } catch {
            // The level can drop between launch and the first effect. Stop
            // the effect and recover availability only, never replay it.
            if driver?.engaged == false { driver = nil; simulated = true }
            select("system")
            handleProbeFailure(error, attempt: 0)
        }
    }

    func tap() {
        let now = clock
        if recording == nil {
            looping = false
            beat = nil
            recording = TapRecorder()
        }
        guard recording?.tap(at: now) == true else {
            notice(localized("再慢一点，至少间隔 0.4 秒", "Space taps by at least 0.4 seconds"))
            return
        }
        hint = ""
        if recording?.full == true { finishRecord(automatic: true) }
        else { animate() }
    }

    func finishRecord(automatic: Bool = false) {
        guard let new = recording?.finish(at: automatic ? nil : clock) else { return }
        load(new)
        play()
    }

    func play() {
        if recording != nil { finishRecord(); return }
        looping.toggle()
        beat = nil
        began = clock
        animate()
    }

    private func load(_ pattern: Rhythm) {
        rhythm = pattern
        recording = nil
        looping = false
        beat = nil
        if save { defaults.set(pattern.code, forKey: "pattern") }
    }

    func cancelRecording() {
        recording = nil
        hint = ""
        animate()
    }

    private func notice(_ word: String) {
        hint = word
        hintUntil = clock + 2.2
        animate()
    }

    func copyPattern() {
        let board = NSPasteboard.general
        board.clearContents()
        let ok = board.setString(rhythm.code, forType: .string)
        notice(ok ? localized("节奏码已复制，可发给朋友", "Rhythm code copied. Share it with a friend.")
                  : localized("复制失败", "Couldn’t copy"))
    }

    func pastePattern() {
        guard let code = NSPasteboard.general.string(forType: .string), let r = Rhythm(code: code) else {
            notice(localized("剪贴板里没有有效的 AG1 节奏码", "No valid AG1 code on the clipboard"))
            return
        }
        load(r)
        notice(localized("已导入，点击循环播放", "Imported. Press play to loop."))
    }
}
