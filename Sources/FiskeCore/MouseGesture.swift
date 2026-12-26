import Foundation

/// Everything Fiske can recognise on the mouse surface.
public enum MouseGesture: String, Codable, CaseIterable, Identifiable, Sendable, CodingKeyRepresentable {
    case threeFingerTap
    case threeFingerSwipeLeft
    case threeFingerSwipeRight
    case threeFingerSwipeUp
    case threeFingerSwipeDown
    case oneFingerTap
    case twoFingerTap
    case twoFingerClick
    case threeFingerClick

    public var id: String { rawValue }

    public var fingers: Int {
        switch self {
        case .oneFingerTap: return 1
        case .twoFingerTap, .twoFingerClick: return 2
        default: return 3
        }
    }

    public var isSwipe: Bool {
        switch self {
        case .threeFingerSwipeLeft, .threeFingerSwipeRight, .threeFingerSwipeUp, .threeFingerSwipeDown: return true
        default: return false
        }
    }

    public var isClick: Bool { self == .twoFingerClick || self == .threeFingerClick }

    public static func tap(fingers: Int) -> MouseGesture? {
        switch fingers {
        case 1: return .oneFingerTap
        case 2: return .twoFingerTap
        case 3: return .threeFingerTap
        default: return nil
        }
    }

    public static func click(fingers: Int) -> MouseGesture? {
        switch fingers {
        case 2: return .twoFingerClick
        case 3: return .threeFingerClick
        default: return nil
        }
    }
}
