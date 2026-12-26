import AppKit
import SwiftUI
import LumenKit

enum PanelPage { case controls, welcome, settings, guide }

@MainActor
final class PanelModel: ObservableObject {
    static let localModes = [
        Effect(id: "steady", title: localized("常亮", "Steady"), icon: "sun.max", summary: ""),
        Effect(id: "breathe", title: localized("呼吸", "Breathe"), icon: "wind", summary: ""),
        Effect(id: "rhythm", title: localized("自编节奏", "Rhythm"), icon: "waveform", summary: "")
    ]

    @Published var page: PanelPage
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
    private var hintUntil = 0.0
    private var clock: Double { ProcessInfo.processInfo.systemUptime }
    private var suspended = false

    init(extras: ExtraEffects?, preview: Bool, save: Bool = true, defaults: UserDefaults = .standard,
         openLight: @escaping () throws -> LightPort = { try LidLight() }) {
        self.extras = extras
        self.save = save
        manualPreview = preview
        self.defaults = defaults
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
        if page == .guide { showSettings(); return }
        if save && !manualPreview { defaults.set(true, forKey: "welcomeSeen") }
        page = .controls
    }

    func showSettings() {
        desktop.refresh()
        page = .settings
    }

    func retry() {
        if mode != "system" { select("system") }
        connect()
    }

    var effect: Effect? { extras?.modes.first { $0.id == mode } }
    var title: String {
        if mode == "system" { return localized("跟随系统", "Automatic") }
        if mode == "off" { return localized("已熄灭", "Light off") }
        return (Self.localModes + (extras?.modes ?? [])).first { $0.id == mode }?.title ?? ""
    }
    var isOff: Bool { mode == "off" }
    var hasExtras: Bool { extras != nil }

    func connect() {
        guard mode == "system" else { return }
        problem = nil
        driver = nil
        simulated = true
        if manualPreview { return }
        do {
            let port = try openLight()
            driver = LightServo(port: port)
            level = port.factor ?? 1
            simulated = false
        } catch { problem = Self.message(error) }
    }

    static func message(_ error: Error) -> String {
        switch error as? LampError {
        case .unsupported: return localized("仅预览 · 实灯需要 PROLED XDR 和 macOS 27。", "Preview only · Requires PROLED XDR and macOS 27.")
        case .disabled: return localized("系统已禁用背盖灯，当前仅预览。", "Logo disabled by macOS. Preview only.")
        case .sleeping: return localized("请打开并唤醒内置屏幕后重试。", "Open and wake the built-in display, then retry.")
        case .busy: return localized("背盖灯正在调节。请先退出其他控灯软件。", "Light busy. Close other light controllers first.")
        case .unresponsive: return localized("背盖灯未响应，已停止控制。", "No light response. Control stopped.")
        case .unavailable: return localized("无法访问背盖灯，当前仅预览。", "Light unavailable. Preview only.")
        case nil: return error.localizedDescription
        }
    }

    func togglePower() {
        guard !suspended else { return }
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
        guard !suspended, !manualPreview, page != .welcome else { return false }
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
        if let choice, effect.choices.indices.contains(choice) { next.choice = choice }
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
        guard !suspended || id == "system" else { return }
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
                catch { problem = Self.message(error) }
                readyAt = clock + 0.35
            }
            level = 1
            if !simulated && problem == nil && !suspended {
                // Immediately after release the port can still read zero.
                // Take one sample once the system's fade has finished.
                if clock < readyAt {
                    DispatchQueue.main.asyncAfter(deadline: .now() + (readyAt - clock)) { [weak self] in
                        guard let self, !self.suspended, self.mode == "system", self.problem == nil else { return }
                        self.connect()
                    }
                } else { connect() }
            }
            return
        }
        if let effect {
            var value = parameters ?? preferredOptions(for: effect)
            if manualPreview && effect.allowsDemo { value.demo = true }
            options = value
            do {
                if let adjustable = extras as? AdjustableEffects {
                    try adjustable.start(id, options: value, now: clock)
                } else {
                    guard !value.demo else { throw LampError.unavailable }
                    try extras?.start(id, choice: value.choice, now: clock)
                }
            } catch {
                select("system")
                problem = Self.message(error)
                return
            }
        }
        animate()
    }

    func sleep() {
        suspended = true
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

    private func tick() {
        let now = clock
        let elapsed = max(0, now - began)
        if !hint.isEmpty && now > hintUntil { hint = "" }
        let value: Double
        var idle = false
        switch mode {
        case "system": return
        case "off": value = 0; idle = true
        case "steady": value = 1; idle = true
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
        let target = max(0, min(1, value * brightness))
        if now < readyAt { return }
        do {
            try driver?.drive(to: target, at: now)
            let shown = driver?.level ?? target
            if abs(shown - level) >= 0.003 || (shown == 0 && level != 0) { level = shown }
            if idle && (driver?.settled ?? true) { schedule(0.75) }
        } catch {
            select("system")
            driver = nil
            simulated = true
            problem = Self.message(error)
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
