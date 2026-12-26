import CoreGraphics
import XCTest
@testable import Fiske

final class SystemShortcutTests: XCTestCase {
    private let fallback = SystemShortcut.key(21, [.maskControl, .maskShift, .maskCommand])

    func testReadsCustomKey() {
        let entry: [String: Any] = ["enabled": true, "value": ["type": "standard", "parameters": [52, 21, 1_441_792]] as [String: Any]]
        XCTAssertEqual(SystemShortcut.parse(entry, fallback: .disabled), fallback)
    }

    func testDisabledMissingAndMalformed() {
        XCTAssertEqual(SystemShortcut.parse(["enabled": false], fallback: fallback), .disabled)
        XCTAssertEqual(SystemShortcut.parse(nil, fallback: fallback), fallback)
        XCTAssertEqual(SystemShortcut.parse(["enabled": true, "value": ["parameters": [1]]] as [String: Any], fallback: fallback), fallback)
    }
}
