import XCTest
@testable import FiskeCore

final class GestureRecognizerTests: XCTestCase {
    private var recognizer = GestureRecognizer()

    override func setUp() { recognizer = GestureRecognizer() }

    private func fingers(_ n: Int, dx: Double = 0, dy: Double = 0, firstID: Int = 1) -> [Contact] {
        (0..<n).map { Contact(id: firstID + $0, x: 12 + Double($0) * 13 + dx, y: 55 + dy) }
    }

    /// Plays frames 10 ms apart and returns every gesture recognised.
    private func play(_ frames: [[Contact]], from start: Double = 0) -> [MouseGesture] {
        frames.enumerated().compactMap { recognizer.update($1, at: start + Double($0) * 0.01) }
    }

    private func swipe(dx: Double, dy: Double, count: Int = 3) -> [[Contact]] {
        (0...20).map { fingers(count, dx: dx * Double($0) / 20, dy: dy * Double($0) / 20) } + [[]]
    }

    func testTaps() {
        for (count, gesture) in [(1, MouseGesture.oneFingerTap), (2, .twoFingerTap), (3, .threeFingerTap)] {
            recognizer.reset()
            XCTAssertEqual(play(Array(repeating: fingers(count), count: 8) + [[], []]), [gesture])
        }
    }

    func testStaggeredTapCountsAllFingers() {
        let f = fingers(3)
        let frames = [[f[0]], [f[0], f[1]], f, f, f, [f[0], f[2]], [f[2]], []]
        XCTAssertEqual(play(frames), [.threeFingerTap])
    }

    func testFourFingerTapIsIgnored() {
        XCTAssertEqual(play(Array(repeating: fingers(4), count: 6) + [[]]), [])
    }

    func testLongPressIsNotATap() {
        XCTAssertEqual(play(Array(repeating: fingers(3), count: 60) + [[]]), [])
    }

    func testRestingFingerDoesNotJoinATap() {
        let rest = Contact(id: 99, x: 3, y: 30)
        let frames = Array(repeating: [rest], count: 60)
            + Array(repeating: [rest] + fingers(2), count: 6) + [[rest], [rest]]
        XCTAssertEqual(play(frames), [.twoFingerTap])
    }

    func testFingerLeftDownSpoilsTheTap() {
        let f = fingers(3)
        let frames = Array(repeating: f, count: 6) + Array(repeating: [f[0]], count: 60) + [[]]
        XCTAssertEqual(play(frames), [])
    }

    func testClickCancelsTap() {
        XCTAssertEqual(play(Array(repeating: fingers(3), count: 4)), [])
        recognizer.cancelTap()
        XCTAssertEqual(play([[], []], from: 0.05), [])
    }

    func testSwipesInFourDirections() {
        let cases: [(Double, Double, MouseGesture)] = [
            (-20, 0, .threeFingerSwipeLeft), (20, 0, .threeFingerSwipeRight),
            (0, 20, .threeFingerSwipeUp), (0, -20, .threeFingerSwipeDown),
        ]
        for (dx, dy, gesture) in cases {
            recognizer.reset()
            XCTAssertEqual(play(swipe(dx: dx, dy: dy)), [gesture])
        }
    }

    func testSwipeFiresOncePerTouch() {
        XCTAssertEqual(play(swipe(dx: 60, dy: 0)), [.threeFingerSwipeRight])
    }

    func testTwoFingersAndDiagonalsDoNotSwipe() {
        XCTAssertEqual(play(swipe(dx: 25, dy: 0, count: 2)), [])
        recognizer.reset()
        XCTAssertEqual(play(swipe(dx: 20, dy: 19)), [])
    }

    func testScrollingWithTwoFingersRestingDoesNotSwipe() {
        let frames = (0...30).map { i -> [Contact] in
            var f = fingers(3)
            f[1].y += Double(i) * 1.5
            return f
        }
        XCTAssertEqual(play(frames), [])
        XCTAssertFalse(recognizer.isSwiping)
    }

    func testIsSwipingCoversTheMovementThenClears() {
        _ = play((0...8).map { fingers(3, dx: Double($0)) })
        XCTAssertTrue(recognizer.isSwiping)
        _ = play([[]], from: 0.2)
        XCTAssertFalse(recognizer.isSwiping)
    }

    func testSensitivityChangesSwipeDistance() {
        let frames = swipe(dx: 9, dy: 0)
        recognizer = GestureRecognizer(tuning: .init(sensitivity: 0))
        XCTAssertEqual(play(frames), [])
        recognizer = GestureRecognizer(tuning: .init(sensitivity: 1))
        XCTAssertEqual(play(frames), [.threeFingerSwipeRight])
    }
}
