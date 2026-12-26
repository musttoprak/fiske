import Foundation

/// One finger on the surface. Positions are millimetres from the bottom-left corner.
public struct Contact: Equatable, Sendable, Identifiable {
    public var id: Int
    public var x: Double
    public var y: Double

    public init(id: Int, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

/// Turns raw finger frames into gestures.
///
/// A mouse is always being held, so unlike a trackpad there are usually fingers
/// resting on it. Taps are therefore judged per finger (short and still), and a
/// swipe needs all three fingers to travel together; resting fingers do neither.
public struct GestureRecognizer: Sendable {
    public struct Tuning: Equatable, Sendable {
        public var tapDuration = 0.22
        public var tapTravel = 3.0
        /// Fingers of one tap must land within this many seconds of each other.
        public var tapSpread = 0.10
        public var swipeTravel = 12.0
        /// Movement at which a swipe is likely enough to hold back scrolling.
        public var swipeHint = 3.0

        public init(sensitivity: Double = 0.5) {
            let s = min(max(sensitivity, 0), 1)
            swipeTravel = 18 - 12 * s
            tapDuration = 0.16 + 0.12 * s
        }
    }

    private struct Track {
        var start: Double
        var origin: Contact
        var last: Contact
        var travel = 0.0
        var canTap = true
    }

    public var tuning: Tuning
    /// True while three fingers are moving together, so scrolling can be muted.
    public private(set) var isSwiping = false

    private var tracks: [Int: Track] = [:]
    private var tapStarts: [Double] = []
    private var baseline: [Int: Contact] = [:]
    private var swipeFired = false

    public init(tuning: Tuning = Tuning()) {
        self.tuning = tuning
    }

    /// Forgets the tap in progress. Call when a button is pressed.
    public mutating func cancelTap() {
        tapStarts.removeAll()
        for id in tracks.keys { tracks[id]?.canTap = false }
    }

    public mutating func reset() {
        self = GestureRecognizer(tuning: tuning)
    }

    public mutating func update(_ contacts: [Contact], at time: Double) -> MouseGesture? {
        // Two contacts with one id would be corrupt data; keep the last.
        let current = Dictionary(contacts.map { ($0.id, $0) }, uniquingKeysWith: { $1 })

        for (id, contact) in current {
            if var track = tracks[id] {
                track.last = contact
                track.travel = max(track.travel, hypot(contact.x - track.origin.x, contact.y - track.origin.y))
                tracks[id] = track
            } else {
                tracks[id] = Track(start: time, origin: contact, last: contact)
            }
        }

        if let swipe = updateSwipe(current) {
            cancelTap()
            dropLifted(current)
            return swipe
        }
        return updateTap(current, at: time)
    }

    private mutating func dropLifted(_ current: [Int: Contact]) {
        tracks = tracks.filter { current[$0.key] != nil }
    }

    private mutating func updateSwipe(_ current: [Int: Contact]) -> MouseGesture? {
        if current.count < 2 { isSwiping = false }
        guard current.count == 3 else {
            baseline.removeAll()
            swipeFired = false
            return nil
        }
        if Set(baseline.keys) != Set(current.keys) {
            baseline = current
            swipeFired = false
        }
        guard !swipeFired else { return nil }

        let moves = current.values.map { c -> (dx: Double, dy: Double) in
            let b = baseline[c.id]!
            return (c.x - b.x, c.y - b.y)
        }
        let dx = moves.map(\.dx).reduce(0, +) / 3
        let dy = moves.map(\.dy).reduce(0, +) / 3
        let horizontal = abs(dx) > abs(dy)
        let main = horizontal ? dx : dy
        let side = horizontal ? dy : dx
        let sign = main < 0 ? -1.0 : 1.0

        func together(_ travel: Double) -> Bool {
            abs(main) >= travel && abs(main) > abs(side) * 1.5
                && moves.allSatisfy { (horizontal ? $0.dx : $0.dy) * sign >= travel * 0.4 }
        }
        if together(tuning.swipeHint) { isSwiping = true }
        guard together(tuning.swipeTravel) else { return nil }

        swipeFired = true
        if horizontal { return main > 0 ? .threeFingerSwipeRight : .threeFingerSwipeLeft }
        return main > 0 ? .threeFingerSwipeUp : .threeFingerSwipeDown
    }

    private mutating func updateTap(_ current: [Int: Contact], at time: Double) -> MouseGesture? {
        for (_, track) in tracks.filter({ current[$0.key] == nil }) {
            let isTap = track.canTap && track.travel <= tuning.tapTravel && time - track.start <= tuning.tapDuration
            if isTap {
                tapStarts.append(track.start)
            } else if track.canTap && time - track.start <= tuning.tapDuration {
                // A quick flick is not part of a tap; it spoils the whole group.
                dropLifted(current)
                cancelTap()
                return nil
            }
        }
        dropLifted(current)

        guard let first = tapStarts.min(), let last = tapStarts.max() else { return nil }
        // Wait while a finger that may belong to this tap is still down.
        let partners = tracks.values.filter { abs($0.start - first) <= tuning.tapSpread }
        if partners.contains(where: { $0.canTap && time - $0.start <= tuning.tapDuration }) { return nil }

        let count = tapStarts.count
        tapStarts.removeAll()
        guard partners.isEmpty, last - first <= tuning.tapSpread else { return nil }
        return MouseGesture.tap(fingers: count)
    }
}
