import Foundation

/// Optional effects supply a normalized frame. Community builds provide none.
public struct Effect: Identifiable {
    public let id: String
    public let title: String
    public let icon: String
    public let summary: String
    public let choices: [String]
    public let defaultChoice: Int

    public init(id: String, title: String, icon: String, summary: String,
                choices: [String] = [], defaultChoice: Int = 0) {
        self.id = id
        self.title = title
        self.icon = icon
        self.summary = summary
        self.choices = choices
        self.defaultChoice = defaultChoice
    }
}

public struct EffectFrame {
    public var level: Double
    public var caption: String
    public var finished: Bool
    public init(_ level: Double, _ caption: String = "", finished: Bool = false) {
        self.level = level
        self.caption = caption
        self.finished = finished
    }
}

@MainActor public protocol ExtraEffects: AnyObject {
    var modes: [Effect] { get }
    func start(_ id: String, choice: Int, now: Double) throws
    func frame(now: Double) -> EffectFrame
    func stop()
}

public func localized(_ chinese: String, _ english: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}
