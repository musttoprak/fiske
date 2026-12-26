import CoreGraphics
import FiskeCore
import Foundation

/// Joins finger frames with the system's click and scroll events.
///
/// Frames arrive on the touch thread and events on a dedicated tap thread, so all
/// mutable state sits behind one lock and actions are handed to the main queue.
final class Engine: @unchecked Sendable {
    /// Marks events Fiske posts, so it never reacts to itself.
    static let eventTag: Int64 = 0x4649534B

    var onGesture: ((MouseGesture, Action) -> Void)?
    var onScrollStep: ((ScrollMode, Double) -> Void)?
    var onContacts: (([Contact]) -> Void)?

    private enum Click { case passThrough, middle, swallowed }
    private enum ScrollRoute: Equatable { case untouched, mouse, mode(ScrollMode) }

    private let lock = NSLock()
    private var settings = FiskeSettings()
    private var frontApp: String?
    private var recognizer = GestureRecognizer()
    private var contacts: [Contact] = []
    private var trackpadFingers = 0
    private var touchCursor = CGPoint.zero

    private var click = Click.passThrough
    private var route = ScrollRoute.untouched
    private var muteMomentum = false
    private var naturalScrolling = true
    private var lineScaler = IntegerScaler()
    private var pointScaler = IntegerScaler()

    private var tap: CFMachPort?

    // MARK: Inputs

    func apply(_ new: FiskeSettings) {
        lock.withLock {
            settings = new
            recognizer.tuning = .init(sensitivity: new.sensitivity)
        }
    }

    func setFrontApp(_ bundleID: String?) { lock.withLock { frontApp = bundleID } }
    func setTrackpadFingers(_ count: Int) { lock.withLock { trackpadFingers = count } }

    func handleFrame(_ new: [Contact], at time: Double) {
        let cursor = CGEvent(source: nil)?.location ?? .zero
        let result = lock.withLock { () -> (MouseGesture, Action)? in
            if new.count > contacts.count { touchCursor = cursor }
            contacts = new
            guard let gesture = recognizer.update(new, at: time) else { return nil }
            // Lifting a finger while moving the mouse is not a tap.
            if !gesture.isSwipe, hypot(cursor.x - touchCursor.x, cursor.y - touchCursor.y) > 6 { return nil }
            return (gesture, settings.action(for: gesture, in: frontApp))
        }
        onContacts?(new)
        if let (gesture, action) = result { report(gesture, action) }
    }

    private func report(_ gesture: MouseGesture, _ action: Action) {
        DispatchQueue.main.async { self.onGesture?(gesture, action) }
    }

    // MARK: Event tap

    var isTapRunning: Bool { lock.withLock { tap != nil } }

    /// Needs Accessibility permission; returns false without it.
    func startEventTap() -> Bool {
        if isTapRunning { return true }
        let types: [CGEventType] = [.scrollWheel, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
                                    .rightMouseDown, .rightMouseUp, .rightMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            let engine = Unmanaged<Engine>.fromOpaque(info!).takeUnretainedValue()
            return engine.process(type, event).map { Unmanaged.passUnretained($0) }
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        lock.withLock { tap = port }
        let thread = Thread {
            let source = CFMachPortCreateRunLoopSource(nil, port, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            CFRunLoopRun()
        }
        thread.name = "fiske.events"
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    /// Returns the event to deliver, or nil to swallow it.
    func process(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = lock.withLock({ tap }) { CGEvent.tapEnable(tap: tap, enable: true) }
            return event
        }
        guard event.getIntegerValueField(.eventSourceUserData) != Self.eventTag else { return event }
        return type == .scrollWheel ? processScroll(event) : processClick(type, event)
    }

    // MARK: Clicks

    private func processClick(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        var fired: (MouseGesture, Action)?
        let state = lock.withLock { () -> Click in
            if type == .leftMouseDown || type == .rightMouseDown {
                recognizer.cancelTap()
                click = .passThrough
                if let gesture = MouseGesture.click(fingers: contacts.count) {
                    let action = settings.action(for: gesture, in: frontApp)
                    if action.kind != .none {
                        fired = (gesture, action)
                        click = action.kind == .middleClick ? .middle : .swallowed
                    }
                }
            }
            let current = click
            if type == .leftMouseUp || type == .rightMouseUp { click = .passThrough }
            return current
        }

        switch state {
        case .passThrough:
            return event
        case .middle:
            // Rewriting the real click keeps middle-button dragging working.
            switch type {
            case .leftMouseDown, .rightMouseDown: event.type = .otherMouseDown
            case .leftMouseUp, .rightMouseUp: event.type = .otherMouseUp
            default: event.type = .otherMouseDragged
            }
            event.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            if let (gesture, _) = fired { report(gesture, .none) } // Already performed.
            return event
        case .swallowed:
            if let (gesture, action) = fired { report(gesture, action) }
            if type == .leftMouseDragged || type == .rightMouseDragged {
                event.type = .mouseMoved
                return event
            }
            return nil
        }
    }

    // MARK: Scrolling

    private func processScroll(_ event: CGEvent) -> CGEvent {
        // Wheel mice send non-continuous events; Fiske leaves them alone.
        guard event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0 else { return event }
        let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
        let momentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
        let points = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
        var step: (ScrollMode, Double)?

        lock.lock()
        let begins = momentum == 0 && (phase == 1 || phase == 128 || phase == 0)
        if begins {
            route = chooseRoute(event.flags)
            muteMomentum = false
            if phase != 0 {
                lineScaler.reset()
                pointScaler.reset()
            }
        }
        if recognizer.isSwiping { muteMomentum = true }

        if muteMomentum {
            // Zeroed rather than dropped, so apps still see the scroll end properly.
            Self.clear(event)
        } else {
            switch route {
            case .untouched:
                break
            case .mouse:
                let speed = settings.scrollSpeed
                let vertical = settings.reverseScroll ? -speed : speed
                if speed != 1 || vertical != speed { rescale(event, vertical: vertical, horizontal: speed) }
            case .mode(let mode):
                if momentum == 0, points != 0 { step = (mode, naturalScrolling ? -points : points) }
                Self.clear(event)
            }
        }
        lock.unlock()

        if let (mode, distance) = step {
            DispatchQueue.main.async { self.onScrollStep?(mode, distance) }
        }
        return event
    }

    /// Decided once when a scroll begins, and kept through its momentum.
    private func chooseRoute(_ flags: CGEventFlags) -> ScrollRoute {
        guard settings.isActive(in: frontApp), !contacts.isEmpty, trackpadFingers < 2 else { return .untouched }
        let held = flags.intersection([.maskAlternate, .maskControl, .maskCommand, .maskShift])
        let mode: ScrollMode
        switch held {
        case .maskAlternate: mode = settings.optionScroll
        case .maskControl: mode = settings.controlScroll
        case .maskCommand: mode = settings.commandScroll
        default: mode = .normal
        }
        guard mode != .normal else { return .mouse }
        naturalScrolling = UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
        return .mode(mode)
    }

    private func rescale(_ event: CGEvent, vertical: Double, horizontal: Double) {
        let lineY = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let lineX = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
        let fixedY = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        let fixedX = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)
        let pointY = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
        let pointX = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
        // Order matters: setting a line delta makes the system overwrite the others.
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: lineScaler.scale(lineY, by: vertical))
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: Int64(Double(lineX) * horizontal))
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: fixedY * vertical)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: fixedX * horizontal)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: pointScaler.scale(pointY, by: vertical))
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: Int64(Double(pointX) * horizontal))
    }

    private static func clear(_ event: CGEvent) {
        for field in [CGEventField.scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2] {
            event.setIntegerValueField(field, value: 0)
        }
        for field in [CGEventField.scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2,
                      .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2] {
            event.setDoubleValueField(field, value: 0)
        }
    }
}
