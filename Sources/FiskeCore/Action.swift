import Foundation

public enum ActionKind: String, Codable, CaseIterable, Sendable {
    case none
    case leftClick, rightClick, middleClick
    case missionControl, appExpose, showDesktop, launcher
    case nextTab, previousTab, closeTab, reopenTab, back, forward
    case playPause, nextTrack, previousTrack, mute
    case screenshot, lockScreen
    case keystroke, openApp, runShortcut
}

/// A key combination. `modifiers` uses CGEventFlags raw bits.
public struct Keystroke: Codable, Equatable, Sendable {
    public var keyCode: UInt16
    public var modifiers: UInt64
    public var label: String

    public init(keyCode: UInt16, modifiers: UInt64, label: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.label = label
    }
}

public struct Action: Codable, Equatable, Sendable {
    public var kind: ActionKind
    /// Used by `.keystroke`.
    public var keystroke: Keystroke?
    /// App path for `.openApp`, shortcut name for `.runShortcut`.
    public var target: String?

    public init(_ kind: ActionKind, keystroke: Keystroke? = nil, target: String? = nil) {
        self.kind = kind
        self.keystroke = keystroke
        self.target = target
    }

    public static let none = Action(.none)
}
