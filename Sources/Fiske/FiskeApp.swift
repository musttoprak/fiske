import AppKit
import SwiftUI

@main
enum Main {
    @MainActor
    static func main() {
        if let index = CommandLine.arguments.firstIndex(of: "--snapshots"), index + 1 < CommandLine.arguments.count {
            Snapshots.render(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
        } else {
            FiskeApp.main()
        }
    }
}

struct FiskeApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(model: delegate.model) { delegate.showSettings() }
        } label: {
            MenuLabel(model: delegate.model)
        }
    }
}

private struct MenuLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Image(systemName: model.isTrusted ? "magicmouse.fill" : "exclamationmark.triangle.fill")
        if model.settings.showBatteryInMenuBar, let battery = model.battery {
            Text(L("\(battery)%", "%\(battery)"))
        }
    }
}

private struct MenuContent: View {
    @ObservedObject var model: AppModel
    let openSettings: () -> Void

    var body: some View {
        if !model.isTrusted {
            Button(L("Allow Accessibility access…", "Erişilebilirlik izni ver…")) { model.requestPermission() }
            Divider()
        }
        Toggle(L("Fiske is on", "Fiske açık"), isOn: $model.settings.enabled)
        Toggle(L("Reverse scrolling", "Kaydırmayı ters çevir"), isOn: $model.settings.reverseScroll)
        Divider()
        Button(L("Settings…", "Ayarlar…"), action: openSettings).keyboardShortcut(",")
        Button(L("Quit Fiske", "Fiske’den çık")) { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = AppModel()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // First run, or permission was lost: say so instead of silently doing nothing.
        if !AXIsProcessTrusted() { showSettings() }
    }

    /// Opening Fiske again from Finder or Spotlight shows its window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    func showSettings() {
        let window = window ?? makeSettingsWindow(SettingsView(model: model))
        self.window = window
        window.delegate = self
        model.isWindowVisible = true
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { model.isWindowVisible = false }
}

@MainActor
func makeSettingsWindow(_ view: SettingsView) -> NSWindow {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 840, height: 680),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    window.title = "Fiske"
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: view)
    window.center()
    return window
}
