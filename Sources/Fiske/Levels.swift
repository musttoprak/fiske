import AppKit
import AudioToolbox
import CMultitouch
import SwiftUI

enum Volume {
    /// Returns the new level, or nil when the output has no software volume (HDMI, some DACs).
    static func change(by delta: Double) -> Double? {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr
        else { return nil }

        address.mSelector = kAudioHardwareServiceDeviceProperty_VirtualMainVolume
        address.mScope = kAudioDevicePropertyScopeOutput
        var level = Float32(0)
        size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &level) == noErr else { return nil }
        level = min(max(level + Float32(delta), 0), 1)
        guard AudioObjectSetPropertyData(device, &address, 0, nil, size, &level) == noErr else { return nil }

        if delta > 0 { // Turning the volume up should be audible.
            var muted = UInt32(0)
            address.mSelector = kAudioDevicePropertyMute
            AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &muted)
        }
        return Double(level)
    }
}

enum Brightness {
    /// Works on Apple displays only; external monitors return nil.
    static func change(by delta: Double) -> Double? {
        let display = CGMainDisplayID()
        var level: Float = 0
        guard FSKGetBrightness(display, &level) else { return nil }
        level = min(max(level + Float(delta), 0.02), 1)
        return FSKSetBrightness(display, level) ? Double(level) : nil
    }
}

/// The small level indicator shown while scrolling the volume or brightness.
@MainActor
final class HUD {
    private struct Content: View {
        let symbol: String
        let level: Double

        var body: some View {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 15, weight: .medium)).frame(width: 22)
                GeometryReader { box in
                    Capsule().fill(.primary.opacity(0.15))
                    Capsule().fill(.primary).frame(width: max(box.size.width * level, 6))
                }
                .frame(height: 6)
            }
            .padding(.horizontal, 18)
            .frame(width: 240, height: 46)
            .background(.regularMaterial, in: Capsule())
        }
    }

    private var panel: NSPanel?
    private var hide: DispatchWorkItem?

    func show(symbol: String, level: Double) {
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.contentView = NSHostingView(rootView: Content(symbol: symbol, level: level))
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? .main {
            panel.setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - 120, y: screen.visibleFrame.maxY - 66))
        }
        panel.orderFrontRegardless()
        hide?.cancel()
        let work = DispatchWorkItem { panel.orderOut(nil) }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 46),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        return panel
    }
}
