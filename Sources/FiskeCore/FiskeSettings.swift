import Foundation

/// What scrolling does while a modifier key is held.
public enum ScrollMode: String, Codable, CaseIterable, Sendable {
    case normal, volume, brightness, zoom, tabs
}

public struct AppProfile: Codable, Equatable, Identifiable, Sendable {
    public var bundleID: String
    public var name: String
    /// Turns every Fiske feature off while this app is in front.
    public var paused = false
    /// Only the gestures that differ from the defaults.
    public var overrides: [MouseGesture: Action] = [:]

    public var id: String { bundleID }

    public init(bundleID: String, name: String, paused: Bool = false, overrides: [MouseGesture: Action] = [:]) {
        self.bundleID = bundleID
        self.name = name
        self.paused = paused
        self.overrides = overrides
    }
}

public struct FiskeSettings: Codable, Equatable, Sendable {
    public var enabled = true
    public var gestures: [MouseGesture: Action] = FiskeSettings.defaultGestures
    public var profiles: [AppProfile] = []

    /// 0 = needs a deliberate movement, 1 = reacts to small movements.
    public var sensitivity = 0.5
    public var reverseScroll = false
    public var scrollSpeed = 1.0
    public var optionScroll = ScrollMode.volume
    public var controlScroll = ScrollMode.normal
    public var commandScroll = ScrollMode.normal

    public var showBatteryInMenuBar = true
    public var batteryAlert = true
    public var batteryAlertLevel = 20

    public static let speedRange = 0.25...3.0

    public static let defaultGestures: [MouseGesture: Action] = [
        .threeFingerTap: Action(.middleClick),
        .threeFingerSwipeLeft: Action(.previousTab),
        .threeFingerSwipeRight: Action(.nextTab),
        .threeFingerSwipeUp: Action(.missionControl),
        .threeFingerSwipeDown: Action(.showDesktop),
    ]

    public init() {}

    // Missing or unreadable keys fall back to defaults, so settings survive upgrades.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        let d = FiskeSettings()
        enabled = read(.enabled, d.enabled)
        gestures = read(.gestures, d.gestures)
        profiles = read(.profiles, d.profiles)
        sensitivity = min(max(read(.sensitivity, d.sensitivity), 0), 1)
        reverseScroll = read(.reverseScroll, d.reverseScroll)
        scrollSpeed = min(max(read(.scrollSpeed, d.scrollSpeed), Self.speedRange.lowerBound), Self.speedRange.upperBound)
        optionScroll = read(.optionScroll, d.optionScroll)
        controlScroll = read(.controlScroll, d.controlScroll)
        commandScroll = read(.commandScroll, d.commandScroll)
        showBatteryInMenuBar = read(.showBatteryInMenuBar, d.showBatteryInMenuBar)
        batteryAlert = read(.batteryAlert, d.batteryAlert)
        batteryAlertLevel = read(.batteryAlertLevel, d.batteryAlertLevel)
    }

    public func profile(for bundleID: String?) -> AppProfile? {
        guard let bundleID else { return nil }
        return profiles.first { $0.bundleID == bundleID }
    }

    public func isActive(in bundleID: String?) -> Bool {
        enabled && !(profile(for: bundleID)?.paused ?? false)
    }

    /// The action to run for a gesture, honouring the front app's overrides.
    public func action(for gesture: MouseGesture, in bundleID: String?) -> Action {
        guard isActive(in: bundleID) else { return .none }
        return profile(for: bundleID)?.overrides[gesture] ?? gestures[gesture] ?? .none
    }
}
