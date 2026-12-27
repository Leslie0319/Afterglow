import Foundation

/// Closed-loop control of the relative LED level. No display-brightness writes.
/// Call from a single executor, using monotonic seconds for all time stamps.
public final class LightServo {
    private let port: LightPort
    private var direction: Bool?
    private var issued = -Double.infinity
    private var checked = -Double.infinity
    private var holding = false
    private var endPoint = false
    private var lastRead = -Double.infinity
    private var lastTarget = -1.0
    private var stuckSince: Double?
    private var stuckValue = 0.0
    public private(set) var level = 1.0
    public private(set) var settled = false
    public private(set) var engaged = false

    public init(port: LightPort) { self.port = port }

    /// Read-only preflight. Check again at the first write, since another
    /// controller may take over between opening the panel and selecting a mode.
    public static func availableLevel(_ value: Double?) throws -> Double {
        guard let value, value.isFinite, (0...1).contains(value) else { throw LampError.unavailable }
        guard value >= 0.97 else { throw LampError.busy }
        return value
    }

    private func begin(up: Bool, duration: Double, time: Double) throws {
        // The daemon ignores duplicate states. Reverse very slowly before
        // re-targeting a fade in the same direction.
        if direction == up || direction == nil {
            try port.fade(up: !up, duration: 120)
        }
        try port.fade(up: up, duration: duration)
        direction = up
        issued = time
    }

    public func drive(to raw: Double, at time: Double) throws {
        guard raw.isFinite, time.isFinite else { throw LampError.unavailable }
        let goal = min(1, max(0, raw))
        if !engaged || time - checked > 0.7 {
            try port.check()
            checked = time
        }
        let changed = abs(lastTarget - goal) > 0.001
        if settled && !changed && time - lastRead < 0.65 { return }
        guard let value = port.factor, value.isFinite, (0...1).contains(value) else {
            throw LampError.unavailable
        }
        level = value
        lastRead = time
        if !engaged {
            _ = try Self.availableLevel(value)
            engaged = true
        }
        let delta = goal - value
        let extreme = goal == 0 || goal == 1
        let up = delta > 0
        let tolerance = extreme ? 0.003 : 0.019
        settled = abs(delta) < tolerance
        lastTarget = goal

        // A successful IPC acknowledgement does not guarantee a working LED.
        if abs(delta) > 0.17 {
            if stuckSince == nil || abs(stuckValue - value) > 0.01 {
                stuckSince = time
                stuckValue = value
            } else if let start = stuckSince, time - start > 0.85 {
                throw LampError.unresponsive
            }
        } else {
            stuckSince = nil
        }

        if extreme {
            let rising = goal == 1
            if endPoint && direction == rising && (settled || time - issued < 0.5) { return }
            if settled && direction == nil && rising { return }
            try begin(up: rising, duration: rising ? 0.15 : 0.24, time: time)
            holding = false
            endPoint = true
            return
        }
        if settled {
            if !holding {
                // A bounded counter-fade holds a level between checks.
                try begin(up: !(direction ?? true), duration: 120, time: time)
                holding = true
                endPoint = false
            }
            return
        }
        if !holding && !endPoint && time - issued < 0.090 && direction == up { return }

        // Approach the goal over one control interval. Invert a damped
        // step response to reduce overshoot near either end of the range.
        let remaining = up ? 1 - value : value
        let portion = 0.83 * abs(delta) / max(remaining, 0.001)
        var lo = 0.0, hi = 1.0
        for _ in 0..<12 {
            let s = (lo + hi) / 2
            let x = 6.5 * s
            if 1 - (1 + x) * exp(-x) < portion { lo = s } else { hi = s }
        }
        let duration = min(4.0, max(0.16, 0.095 / hi))
        try begin(up: up, duration: duration, time: time)
        endPoint = false
        holding = false
    }

    /// Restore the normal factor only if we took control and the display is awake.
    public func release() throws {
        guard engaged else { return }
        defer {
            engaged = false
            settled = false
            direction = nil
            holding = false
            endPoint = false
            stuckSince = nil
            issued = -.infinity
            checked = -.infinity
        }
        try port.check()
        try port.fade(up: false, duration: 120)
        try port.fade(up: true, duration: 0.28)
    }
}
