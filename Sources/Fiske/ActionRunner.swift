import AppKit
import CMultitouch
import FiskeCore

@MainActor
final class ActionRunner {
    private let hud = HUD()
    private var tabSteps = StepAccumulator(stepSize: 40)
    private var zoomSteps = StepAccumulator(stepSize: 40)

    func run(_ action: Action) {
        switch action.kind {
        case .none: break
        case .leftClick: click(.left, down: .leftMouseDown, up: .leftMouseUp)
        case .rightClick: click(.right, down: .rightMouseDown, up: .rightMouseUp)
        case .middleClick: click(.center, down: .otherMouseDown, up: .otherMouseUp)
        case .missionControl: _ = FSKDockNotify("com.apple.expose.awake" as CFString)
        case .appExpose: _ = FSKDockNotify("com.apple.expose.front.awake" as CFString)
        case .showDesktop: _ = FSKDockNotify("com.apple.showdesktop.awake" as CFString)
        case .launcher: openFirst(["/System/Applications/Apps.app", "/System/Applications/Launchpad.app"])
        case .nextTab: Keyboard.press(48, .maskControl)
        case .previousTab: Keyboard.press(48, [.maskControl, .maskShift])
        case .closeTab: Keyboard.press(character: "w", .maskCommand)
        case .reopenTab: Keyboard.press(character: "t", [.maskCommand, .maskShift])
        case .back: navigate(menuKey: "[", mouseButton: 3)
        case .forward: navigate(menuKey: "]", mouseButton: 4)
        case .playPause: Keyboard.pressMediaKey(16)
        case .nextTrack: Keyboard.pressMediaKey(17)
        case .previousTrack: Keyboard.pressMediaKey(18)
        case .mute: Keyboard.pressMediaKey(7)
        case .screenshot: copyScreenArea()
        case .lockScreen: Keyboard.press(character: "q", [.maskCommand, .maskControl])
        case .keystroke:
            if let key = action.keystroke { Keyboard.press(key.keyCode, CGEventFlags(rawValue: key.modifiers)) }
        case .openApp:
            if let path = action.target { openFirst([path]) }
        case .runShortcut:
            if let name = action.target { runShortcut(name) }
        }
    }

    /// `distance` is in points; positive means the fingers moved up.
    func scroll(_ mode: ScrollMode, by distance: Double) {
        switch mode {
        case .normal: break
        case .volume:
            if let level = Volume.change(by: distance / 700) {
                hud.show(symbol: level == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", level: level)
            }
        case .brightness:
            if let level = Brightness.change(by: distance / 700) { hud.show(symbol: "sun.max.fill", level: level) }
        case .zoom:
            let steps = zoomSteps.add(distance)
            for _ in 0..<abs(steps) {
                // "=" is the unshifted zoom key on US-style layouts.
                let zoomIn = Keyboard.keyCode(for: "+")?.shifted == false ? "+" : "="
                Keyboard.press(character: steps > 0 ? zoomIn : "-", .maskCommand)
            }
        case .tabs:
            let steps = tabSteps.add(distance)
            for _ in 0..<abs(steps) { run(Action(steps > 0 ? .previousTab : .nextTab)) }
        }
    }

    private func click(_ button: CGMouseButton, down: CGEventType, up: CGEventType) {
        guard let location = CGEvent(source: nil)?.location else { return }
        for type in [down, up] {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: button)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.setIntegerValueField(.eventSourceUserData, value: Engine.eventTag)
            event?.post(tap: .cghidEventTap)
        }
    }

    private func openFirst(_ paths: [String]) {
        guard let path = paths.first(where: FileManager.default.fileExists) else { NSSound.beep(); return }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init())
    }

    /// Starts macOS's own "copy picture of selected area". The system takes the picture,
    /// so Fiske needs no Screen Recording permission and nothing stays on screen.
    private func copyScreenArea() {
        switch SystemShortcut.copyScreenArea() {
        case .key(let code, let flags):
            Keyboard.press(code, flags)
        case .disabled:
            // The user turned the shortcut off; macOS will ask for Screen Recording here.
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", "-c"]
            try? process.run()
        }
    }

    private func runShortcut(_ name: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["run", name]
        try? process.run()
    }

    /// ⌘[ cannot be typed on many layouts, so press the menu item that owns it.
    /// Apps without one get the "back" button of a five-button mouse.
    private func navigate(menuKey: String, mouseButton: UInt32) {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        DispatchQueue.global(qos: .userInteractive).async {
            if MenuItems.press(key: menuKey, pid: pid) { return }
            DispatchQueue.main.async {
                self.click(CGMouseButton(rawValue: mouseButton)!, down: .otherMouseDown, up: .otherMouseUp)
            }
        }
    }
}

private enum MenuItems {
    static func press(key: String, pid: pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        guard let bar: AXUIElement = value(app, kAXMenuBarAttribute) else { return false }
        for title in children(bar) {
            for menu in children(title) {
                for item in children(menu) where value(item, kAXMenuItemCmdCharAttribute) == key
                    && value(item, kAXMenuItemCmdModifiersAttribute) == 0 {
                    // A disabled "Back" means there is nowhere to go; that is not a failure.
                    AXUIElementPerformAction(item, kAXPressAction as CFString)
                    return true
                }
            }
        }
        return false
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] { value(element, kAXChildrenAttribute) ?? [] }

    private static func value<T>(_ element: AXUIElement, _ name: String) -> T? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &result) == .success else { return nil }
        return result as? T
    }
}
