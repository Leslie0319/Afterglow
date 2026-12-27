import Foundation

/// A provider can offer a separate, explicit setup action. The host never
/// performs it on launch, mode selection, power toggles, or demonstration.
public struct EffectAction {
    public let title: String
    public let perform: @MainActor () -> Void

    public init(_ title: String, perform: @escaping @MainActor () -> Void) {
        self.title = title
        self.perform = perform
    }
}

/// Optional effects supply a normalized frame. Community builds provide none.
public struct Effect: Identifiable {
    public let id: String
    public let title: String
    public let icon: String
    public let summary: String
    public let choices: [String]
    public let defaultChoice: Int
    public let styles: [String]
    public let defaultStyle: Int
    public let allowsDemo: Bool
    public let choiceLabel: String?
    public let setup: EffectAction?
    /// Explain live data access before the first use of this effect.
    public let accessNote: String?
    public let demoAllowsChoices: Bool

    public init(id: String, title: String, icon: String, summary: String,
                choices: [String] = [], defaultChoice: Int = 0,
                styles: [String] = [], defaultStyle: Int = 0,
                allowsDemo: Bool = false, choiceLabel: String? = nil, setup: EffectAction? = nil,
                accessNote: String? = nil, demoAllowsChoices: Bool = true) {
        self.id = id
        self.title = title
        self.icon = icon
        self.summary = summary
        self.choices = choices
        self.defaultChoice = defaultChoice
        self.styles = styles
        self.defaultStyle = defaultStyle
        self.allowsDemo = allowsDemo
        self.choiceLabel = choiceLabel
        self.setup = setup
        self.accessNote = accessNote
        self.demoAllowsChoices = demoAllowsChoices
    }
}

public struct EffectOptions: Equatable {
    public var choice: Int
    public var style: Int
    public var demo: Bool

    public init(choice: Int = 0, style: Int = 0, demo: Bool = false) {
        self.choice = choice
        self.style = style
        self.demo = demo
    }
}

public struct EffectFrame {
    public var level: Double
    public var caption: String
    public var finished: Bool
    /// Release any active fade and wait for another frame without writing.
    public var automatic: Bool

    public init(_ level: Double, _ caption: String = "", finished: Bool = false, automatic: Bool = false) {
        self.level = level
        self.caption = caption
        self.finished = finished
        self.automatic = automatic
    }
}

@MainActor public protocol ExtraEffects: AnyObject {
    var modes: [Effect] { get }
    func start(_ id: String, choice: Int, now: Double) throws
    func frame(now: Double) -> EffectFrame
    func stop()
}

/// A separate, idle instance for the screen-only gallery. The host starts
/// it only with synthetic inputs so that a live effect can keep running.
@MainActor public protocol EffectPreviewProvider: ExtraEffects {
    func makePreview() -> AdjustableEffects
}

/// A provider with asynchronous input can wake an idle panel on a state
/// change. The host still polls occasionally if no event arrives.
@MainActor public protocol ResponsiveEffects: ExtraEffects {
    var requestFrame: (@MainActor () -> Void)? { get set }
}

/// Optional refinement for changing parameters without restarting a provider.
@MainActor public protocol AdjustableEffects: ExtraEffects {
    func start(_ id: String, options: EffectOptions, now: Double) throws
    func adjust(_ options: EffectOptions, now: Double) -> Bool
}

public extension AdjustableEffects {
    func start(_ id: String, choice: Int, now: Double) throws {
        let style = modes.first { $0.id == id }?.defaultStyle ?? 0
        try start(id, options: EffectOptions(choice: choice, style: style), now: now)
    }
}

public func localized(_ chinese: String, _ english: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}
