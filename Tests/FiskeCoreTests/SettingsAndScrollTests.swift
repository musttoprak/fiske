import XCTest
@testable import FiskeCore

final class SettingsAndScrollTests: XCTestCase {
    func testRoundTrip() throws {
        var s = FiskeSettings()
        s.gestures[.twoFingerTap] = Action(.keystroke, keystroke: .init(keyCode: 40, modifiers: 1 << 20, label: "⌘K"))
        s.profiles = [AppProfile(bundleID: "a.b", name: "A", overrides: [.threeFingerTap: Action(.back)])]
        XCTAssertEqual(try JSONDecoder().decode(FiskeSettings.self, from: JSONEncoder().encode(s)), s)
    }

    func testMissingAndInvalidValuesUseDefaults() throws {
        let json = #"{"scrollSpeed": 99, "optionScroll": "teleport", "reverseScroll": true}"#
        let s = try JSONDecoder().decode(FiskeSettings.self, from: Data(json.utf8))
        XCTAssertEqual(s.scrollSpeed, 3)
        XCTAssertEqual(s.optionScroll, .volume)
        XCTAssertTrue(s.reverseScroll)
        XCTAssertEqual(s.gestures, FiskeSettings.defaultGestures)
    }

    func testProfileOverridesAndPause() {
        var s = FiskeSettings()
        s.profiles = [
            AppProfile(bundleID: "editor", name: "Editor", overrides: [.threeFingerTap: .none]),
            AppProfile(bundleID: "game", name: "Game", paused: true),
        ]
        XCTAssertEqual(s.action(for: .threeFingerTap, in: "editor"), .none)
        XCTAssertEqual(s.action(for: .threeFingerSwipeUp, in: "editor").kind, .missionControl)
        XCTAssertEqual(s.action(for: .threeFingerTap, in: "game"), .none)
        XCTAssertEqual(s.action(for: .threeFingerTap, in: nil).kind, .middleClick)
        s.enabled = false
        XCTAssertEqual(s.action(for: .threeFingerTap, in: nil), .none)
    }

    func testStepAccumulator() {
        var a = StepAccumulator(stepSize: 10)
        XCTAssertEqual([4, 4, 4, 25].map { a.add($0) }, [0, 0, 1, 2])
        XCTAssertEqual(a.add(-10), -1)
    }

    func testIntegerScalerKeepsFractionsAndReverses() {
        var s = IntegerScaler()
        XCTAssertEqual((0..<4).map { _ in s.scale(1, by: 0.5) }.reduce(0, +), 2)
        s.reset()
        XCTAssertEqual(s.scale(7, by: -1), -7)
        XCTAssertEqual(s.scale(0, by: 3), 0)
    }
}
