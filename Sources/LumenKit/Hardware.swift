import Darwin
import Foundation
import LumenBridge

public enum Compatibility {
    public static let models: Set<String> = ["Mac17,10", "Mac17,11", "Mac17,12", "Mac17,13"]

    public static var identifier: String {
        var length = 0
        guard sysctlbyname("hw.model", nil, &length, nil, 0) == 0, (1...128).contains(length) else {
            return "Unknown"
        }
        var bytes = [CChar](repeating: 0, count: length)
        guard sysctlbyname("hw.model", &bytes, &length, nil, 0) == 0 else { return "Unknown" }
        return String(cString: bytes)
    }
}

public enum LampError: Error, Equatable {
    case unsupported, unavailable, disabled, sleeping, busy, unresponsive
}

public protocol LightPort: AnyObject {
    var factor: Double? { get }
    func check() throws
    func fade(up: Bool, duration: Double) throws
}

public final class LidLight: LightPort {
    private let light: LMLight
    public init() throws {
        guard Compatibility.models.contains(Compatibility.identifier),
              ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 27 else {
            throw LampError.unsupported
        }
        guard let bridge = LMLight.connect() else { throw LampError.unavailable }
        light = bridge
        try check()
        guard factor != nil else { throw LampError.unavailable }
    }

    public func check() throws {
        guard let mode = light.mode()?.intValue, let closed = light.lidClosed()?.boolValue,
              let logical = light.logicalState()?.intValue else { throw LampError.unavailable }
        guard mode != 0 else { throw LampError.disabled }
        guard mode == 2 else { throw LampError.unsupported }
        guard !closed && logical == 2 else { throw LampError.sleeping }
    }

    public var factor: Double? {
        guard let x = light.factor()?.doubleValue, x.isFinite, (-0.01...1.01).contains(x) else {
            return nil
        }
        return min(1, max(0, x))
    }

    public func fade(up: Bool, duration: Double) throws {
        guard light.fade(up: up, seconds: duration) else { throw LampError.unavailable }
    }
}
