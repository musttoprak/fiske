import AppKit
import Carbon.HIToolbox
import FiskeCore

@MainActor
enum Keyboard {
    static func press(_ code: CGKeyCode, _ flags: CGEventFlags) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { return }
            event.flags = flags
            event.setIntegerValueField(.eventSourceUserData, value: Engine.eventTag)
            event.post(tap: .cghidEventTap)
        }
    }

    /// Presses a shortcut by character, so it works on any layout (Turkish Q and F included).
    static func press(character: String, _ flags: CGEventFlags) {
        guard let match = keyCode(for: character) else { return }
        press(match.code, match.shifted ? flags.union(.maskShift) : flags)
    }

    static func keyCode(for character: String) -> (code: CGKeyCode, shifted: Bool)? {
        for shifted in [false, true] {
            for code in CGKeyCode(0)..<51 where translate(code, shifted: shifted) == character {
                return (code, shifted)
            }
        }
        return nil
    }

    private static func translate(_ code: CGKeyCode, shifted: Bool) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
            var dead: UInt32 = 0, length = 0
            var chars = [UniChar](repeating: 0, count: 4)
            let modifiers = UInt32((cmdKey | (shifted ? shiftKey : 0)) >> 8) & 0xFF
            let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), modifiers, UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &chars)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: chars, count: length).lowercased()
        }
    }

    /// Media keys (play, next, mute) travel as special system events.
    static func pressMediaKey(_ key: Int32) {
        for (state, flags) in [(0xA, 0xA00), (0xB, 0xB00)] {
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(flags)),
                               timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                               data1: Int(key) << 16 | state << 8, data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
    }

    /// Describes a recorded key press, or nil when it has no modifier and is not a function key.
    static func keystroke(from event: NSEvent) -> Keystroke? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock)
        let isFunctionKey = functionKeys[event.keyCode] != nil
        guard isFunctionKey || !flags.isDisjoint(with: [.command, .control, .option]) else { return nil }
        var label = ""
        if flags.contains(.control) { label += "⌃" }
        if flags.contains(.option) { label += "⌥" }
        if flags.contains(.shift) { label += "⇧" }
        if flags.contains(.command) { label += "⌘" }
        label += functionKeys[event.keyCode] ?? namedKeys[event.keyCode]
            ?? event.charactersIgnoringModifiers?.uppercased() ?? "?"
        return Keystroke(keyCode: event.keyCode, modifiers: UInt64(flags.rawValue), label: label)
    }

    private static let functionKeys: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
        109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19",
    ]
    private static let namedKeys: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "␣", 51: "⌫", 53: "⎋", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
    ]
}
