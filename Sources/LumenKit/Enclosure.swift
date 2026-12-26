import Foundation
import IOKit

public enum Enclosure: String, CaseIterable {
    case spaceBlack, silver

    /// For these four MacBook Pro models, macOS CoreTypes maps ECOLOR 1
    /// to silver and 9 to space black. Leave other formats undecided.
    static func decode(model: String, housing: Data) -> Self? {
        guard Compatibility.models.contains(model), housing.count == 16,
              housing.prefix(12).elementsEqual([1] + Array(repeating: UInt8(0), count: 11)) else { return nil }
        switch Array(housing.suffix(4)) {
        case [1, 0, 0, 0]: return .silver
        case [9, 0, 0, 0]: return .spaceBlack
        default: return nil
        }
    }

    public static func detect(model: String) -> Self? {
        guard Compatibility.models.contains(model) else { return nil }
        let node = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/chosen")
        guard node != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(node) }
        guard let raw = IORegistryEntryCreateCFProperty(node, "housing-color" as CFString,
                                                        kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data
        else { return nil }
        return decode(model: model, housing: raw)
    }
}
