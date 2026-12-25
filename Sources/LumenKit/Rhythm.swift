import Foundation

/// A shareable cycle stores successive beat spacings, including the last
/// beat's distance to the next cycle. Times are integral milliseconds.
public struct Rhythm: Equatable, Sendable {
    public static let maxBeats = 16
    public static let range = 400...4000
    public let gaps: [Int]
    public let onsets: [Double]
    public let length: Double

    public init?(gaps: [Int]) {
        guard (1...Self.maxBeats).contains(gaps.count),
              gaps.allSatisfy({ Self.range.contains($0) }) else { return nil }
        var ms = 0
        var positions: [Double] = []
        for gap in gaps {
            positions.append(Double(ms) / 1000)
            ms += gap
        }
        self.gaps = gaps
        self.length = Double(ms) / 1000
        self.onsets = positions
    }

    public static let example = Rhythm(gaps: [480, 480, 960, 1440])!
    public var code: String { "AG1/" + gaps.map(String.init).joined(separator: "-") }

    public init?(code: String) {
        guard code.utf8.count < 128 else { return nil }
        let compact = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard compact.hasPrefix("AG1/") else { return nil }
        let fields = compact.dropFirst(4).split(separator: "-", omittingEmptySubsequences: false)
        var numbers: [Int] = []
        for field in fields {
            guard (3...4).contains(field.utf8.count),
                  field.utf8.allSatisfy({ (48...57).contains($0) }),
                  let ms = Int(field), String(ms) == field else { return nil }
            numbers.append(ms)
        }
        self.init(gaps: numbers)
    }

    public func beat(at elapsed: Double) -> (index: Int, age: Double) {
        let phase = max(0, elapsed).truncatingRemainder(dividingBy: length)
        let index = onsets.lastIndex { $0 <= phase } ?? 0
        return (index, phase - onsets[index])
    }

    public func light(at elapsed: Double) -> Double {
        let beat = beat(at: elapsed)
        let end = min(0.68, Double(gaps[beat.index]) * 0.00085)
        return Curves.pulse(age: beat.age, end: end)
    }
}

public struct TapRecorder {
    public private(set) var taps: [Double] = []
    public init() {}
    public var full: Bool { taps.count == Rhythm.maxBeats }

    @discardableResult public mutating func tap(at time: Double) -> Bool {
        guard time.isFinite, !full else { return false }
        if let last = taps.last, time - last < 0.399999 { return false }
        taps.append(time)
        return true
    }

    /// Stopping records the closing rest. An idle timeout instead uses the
    /// last interval so forgetting to press play does not add a long tail.
    public func finish(at stop: Double? = nil) -> Rhythm? {
        guard let last = taps.last else { return nil }
        func gap(_ seconds: Double) -> Int {
            Int((max(0.4, min(4, seconds)) * 1000).rounded())
        }
        var result = zip(taps.dropFirst(), taps).map { gap($0 - $1) }
        if let stop, stop.isFinite, stop - last >= 0.4, stop - last <= 4 {
            result.append(gap(stop - last))
        } else {
            result.append(result.last ?? 1000)
        }
        return Rhythm(gaps: result)
    }
}

public enum Curves {
    public static func pulse(age: Double, end: Double = 0.5) -> Double {
        guard age >= 0, age < end else { return 0 }
        if age < 0.13 { return 1 }
        let t = (age - 0.13) / max(0.01, end - 0.13)
        return 0.5 + 0.5 * cos(.pi * t)
    }

    public static func breathe(time: Double, period: Double) -> Double {
        let x = time * 2 * .pi / max(2, min(12, period))
        return 0.04 + 0.96 * (0.5 + 0.5 * cos(x))
    }
}
