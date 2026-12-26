import CoreGraphics
import FiskeCore
import XCTest
@testable import Fiske

/// Feeds the engine made-up fingers and events. Nothing is posted to the system.
final class EngineTests: XCTestCase {
    private let engine = Engine()

    private func rest(_ count: Int) {
        engine.handleFrame((0..<count).map { Contact(id: $0, x: 10 + Double($0) * 13, y: 60) }, at: 1)
    }

    private func scroll(y: Int32, phase: Int64 = 1, momentum: Int64 = 0, flags: CGEventFlags = [], continuous: Bool = true) -> CGEvent {
        let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: 0, wheel3: 0)!
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: continuous ? 1 : 0)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
        event.flags = flags
        return engine.process(.scrollWheel, event)!
    }

    private func points(_ event: CGEvent) -> Int64 { event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) }

    private func click(_ type: CGEventType) -> CGEvent? {
        engine.process(type, CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: .left)!)
    }

    private func configure(_ change: (inout FiskeSettings) -> Void) {
        var settings = FiskeSettings()
        change(&settings)
        engine.apply(settings)
    }

    func testReverseAndSpeedApplyToMouseIncludingMomentum() {
        configure { $0.reverseScroll = true; $0.scrollSpeed = 2 }
        rest(1)
        XCTAssertEqual(points(scroll(y: 10)), -20)
        rest(0)
        XCTAssertEqual(points(scroll(y: 6, phase: 0, momentum: 1)), -12)
    }

    func testTrackpadAndWheelMiceAreUntouched() {
        configure { $0.reverseScroll = true }
        engine.setTrackpadFingers(2)
        XCTAssertEqual(points(scroll(y: 10)), 10)
        rest(1)
        XCTAssertEqual(points(scroll(y: 10)), 10)
        engine.setTrackpadFingers(0)
        XCTAssertEqual(points(scroll(y: 10, continuous: false)), 10)
    }

    func testModifierScrollIsConsumedAndReported() {
        configure { $0.optionScroll = .volume }
        rest(1)
        let reported = expectation(description: "step")
        engine.onScrollStep = { mode, distance in
            XCTAssertEqual(mode, .volume)
            XCTAssertEqual(abs(distance), 10)
            reported.fulfill()
        }
        XCTAssertEqual(points(scroll(y: 10, flags: .maskAlternate)), 0)
        // Momentum must neither scroll the page nor keep changing the volume.
        XCTAssertEqual(points(scroll(y: 5, phase: 0, momentum: 1)), 0)
        wait(for: [reported], timeout: 1)
    }

    func testScrollIsMutedDuringSwipe() {
        configure { _ in }
        for step in 0...6 {
            engine.handleFrame((0..<3).map { Contact(id: $0, x: 10 + Double($0) * 13 + Double(step), y: 60) }, at: 1 + Double(step) / 100)
        }
        XCTAssertEqual(points(scroll(y: 10, phase: 2)), 0)
    }

    func testClickBecomesMiddleClickThroughDragAndRelease() {
        configure { $0.gestures[.twoFingerClick] = Action(.middleClick) }
        rest(2)
        XCTAssertEqual(click(.leftMouseDown)?.type, .otherMouseDown)
        rest(0)
        let drag = click(.leftMouseDragged)
        XCTAssertEqual(drag?.type, .otherMouseDragged)
        XCTAssertEqual(drag?.getIntegerValueField(.mouseEventButtonNumber), 2)
        XCTAssertEqual(click(.leftMouseUp)?.type, .otherMouseUp)
        XCTAssertEqual(click(.leftMouseDown)?.type, .leftMouseDown)
    }

    func testClickWithOtherActionIsSwallowed() {
        configure { $0.gestures[.twoFingerClick] = Action(.missionControl) }
        let fired = expectation(description: "gesture")
        engine.onGesture = { _, action in
            XCTAssertEqual(action.kind, .missionControl)
            fired.fulfill()
        }
        rest(2)
        XCTAssertNil(click(.leftMouseDown))
        XCTAssertNil(click(.leftMouseUp))
        wait(for: [fired], timeout: 1)
    }

    func testPausedAppIsLeftAlone() {
        configure {
            $0.reverseScroll = true
            $0.gestures[.twoFingerClick] = Action(.middleClick)
            $0.profiles = [AppProfile(bundleID: "game", name: "Game", paused: true)]
        }
        engine.setFrontApp("game")
        rest(2)
        XCTAssertEqual(points(scroll(y: 10)), 10)
        XCTAssertEqual(click(.leftMouseDown)?.type, .leftMouseDown)
    }
}

@MainActor
final class KeyboardTests: XCTestCase {
    func testCommonShortcutKeysExistOnCurrentLayout() {
        for character in ["w", "t", "q", "-"] {
            XCTAssertNotNil(Keyboard.keyCode(for: character), character)
        }
    }
}
