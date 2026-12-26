import Foundation
import IOKit

enum Battery {
    /// Magic Mouse 1, Magic Mouse 2, Magic Mouse (USB-C). Names are editable, IDs are not.
    private static let productIDs: Set<Int> = [0x030D, 0x0269, 0x0323]

    static func mouseLevel() -> Int? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleDeviceManagementHIDEventService"),
                                           &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func number(_ key: String) -> Int? {
                IORegistryEntryCreateCFProperty(service, key as CFString, nil, 0)?.takeRetainedValue() as? Int
            }
            if let id = number("ProductID"), productIDs.contains(id), let level = number("BatteryPercent") { return level }
        }
        return nil
    }
}
