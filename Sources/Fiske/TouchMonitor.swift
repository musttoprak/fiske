import CMultitouch
import FiskeCore
import Foundation
import IOKit

/// Reads finger positions from the Magic Mouse and notes when a trackpad is in use.
final class TouchMonitor: @unchecked Sendable {
    static let shared = TouchMonitor()

    /// Called on the touch thread with fingers in millimetres.
    var onMouseFrame: (([Contact], Double) -> Void)?
    var onTrackpadFrame: ((Int) -> Void)?
    /// Called on the main thread when a mouse appears or disappears.
    var onConnectionChange: ((Bool) -> Void)?

    private struct Device {
        let ref: FSKDeviceRef
        let isMouse: Bool
        let width: Double
        let height: Double
    }

    private let lock = NSLock()
    private var devices: [Device] = []
    // Kept alive on purpose: a late callback must never see a freed device.
    private var retainedLists: [CFArray] = []
    private var notifyPort: IONotificationPortRef?
    private var pendingScan: DispatchWorkItem?

    func start() {
        scan()
        watchForDevices()
    }

    /// Rescans shortly, merging bursts of connect and wake notifications.
    func scheduleScan(after delay: Double = 1) {
        pendingScan?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.scan() }
        pendingScan = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func scan() {
        let old = lock.withLock { () -> [Device] in
            defer { devices = [] }
            return devices
        }
        for device in old { FSKDeviceStop(device.ref, touchCallback) }

        var found: [Device] = []
        if let list = FSKCopyDevices() {
            retainedLists.append(list)
            for index in 0..<CFArrayGetCount(list) {
                guard let raw = CFArrayGetValueAtIndex(list, index) else { continue }
                let ref = UnsafeMutableRawPointer(mutating: raw)
                var w: Int32 = 0, h: Int32 = 0
                FSKDeviceSurface(ref, &w, &h)
                guard w > 0, h > 0 else { continue }
                // Trackpads are wider than tall; every Magic Mouse is the opposite.
                found.append(Device(ref: ref, isMouse: !FSKDeviceIsBuiltIn(ref) && h > w,
                                    width: Double(w) / 100, height: Double(h) / 100))
            }
        }
        lock.withLock { devices = found }
        for device in found { FSKDeviceStart(device.ref, touchCallback) }

        onMouseFrame?([], ProcessInfo.processInfo.systemUptime)
        onTrackpadFrame?(0)
        onConnectionChange?(found.contains { $0.isMouse })
    }

    fileprivate func handle(_ ref: FSKDeviceRef, _ touches: UnsafeMutablePointer<FSKTouch>?, _ count: Int, _ time: Double) {
        guard let device = lock.withLock({ devices.first { $0.ref == ref } }) else { return }
        var contacts: [Contact] = []
        if let touches {
            for touch in UnsafeBufferPointer(start: touches, count: count) where touch.state == 3 || touch.state == 4 {
                contacts.append(Contact(id: Int(touch.identifier),
                                        x: Double(touch.normalized.position.x) * device.width,
                                        y: Double(touch.normalized.position.y) * device.height))
            }
        }
        if device.isMouse { onMouseFrame?(contacts, time) } else { onTrackpadFrame?(contacts.count) }
    }

    private func watchForDevices() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notifyPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        let callback: IOServiceMatchingCallback = { _, iterator in
            drain(iterator)
            TouchMonitor.shared.scheduleScan()
        }
        for event in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let match = IOServiceMatching("AppleMultitouchDevice")
            if IOServiceAddMatchingNotification(port, event, match, callback, nil, &iterator) == KERN_SUCCESS {
                drain(iterator) // Arms the notification.
            }
        }
    }
}

private func drain(_ iterator: io_iterator_t) {
    while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
}

private func touchCallback(_ device: FSKDeviceRef?, _ touches: UnsafeMutablePointer<FSKTouch>?,
                           _ count: Int32, _ time: Double, _ frame: Int32) -> Int32 {
    if let device { TouchMonitor.shared.handle(device, touches, Int(count), time) }
    return 0
}
