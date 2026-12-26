import AppKit
import SwiftUI

/// Renders the settings window with sample data for the README: `Fiske --snapshots <folder>`.
/// Never touches the user's settings, the mouse or any permission.
@MainActor
enum Snapshots {
    static func render(to folder: URL) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (appearance, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            app.appearance = NSAppearance(named: appearance)
            for tab in SettingsTab.allCases {
                let window = makeSettingsWindow(SettingsView(model: AppModel(demo: true), tab: tab))
                window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
                window.orderFrontRegardless()
                RunLoop.main.run(until: Date().addingTimeInterval(0.5))
                if let frame = window.contentView?.superview, let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) {
                    frame.cacheDisplay(in: frame.bounds, to: image)
                    let url = folder.appendingPathComponent("\(tab.rawValue)-\(suffix).png")
                    try? image.representation(using: .png, properties: [:])?.write(to: url)
                }
                window.close()
            }
        }
    }
}
