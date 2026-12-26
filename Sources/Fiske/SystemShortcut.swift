import CoreGraphics
import Foundation

/// Reads a shortcut from System Settings → Keyboard → Keyboard Shortcuts, where it may have been changed.
enum SystemShortcut: Equatable {
    case key(CGKeyCode, CGEventFlags)
    case disabled

    /// "Copy picture of selected area to the clipboard", ⌃⇧⌘4 unless changed.
    static func copyScreenArea() -> SystemShortcut {
        let all = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys")
        return parse(all?["31"], fallback: .key(21, [.maskControl, .maskShift, .maskCommand]))
    }

    static func parse(_ entry: Any?, fallback: SystemShortcut) -> SystemShortcut {
        guard let entry = entry as? [String: Any] else { return fallback }
        if (entry["enabled"] as? Bool) == false { return .disabled }
        guard let value = entry["value"] as? [String: Any], let numbers = value["parameters"] as? [Int], numbers.count == 3,
              let code = CGKeyCode(exactly: numbers[1]), let flags = UInt64(exactly: numbers[2]) else { return fallback }
        return .key(code, CGEventFlags(rawValue: flags))
    }
}
