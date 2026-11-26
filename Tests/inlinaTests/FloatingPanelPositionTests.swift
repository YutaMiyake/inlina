import AppKit
import XCTest
@testable import inlina

final class FloatingPanelPositionTests: XCTestCase {
    private let visible = NSRect(x: 0, y: 25, width: 1440, height: 850)
    private let size = NSSize(width: 520, height: 380)

    func testPlacesBelowCursorWhenThereIsRoom() {
        let origin = FloatingPanel.origin(near: NSPoint(x: 700, y: 600), size: size, in: visible)
        XCTAssertEqual(origin, NSPoint(x: 440, y: 212))
    }

    func testFlipsAboveCursorNearBottomOfScreen() {
        let origin = FloatingPanel.origin(near: NSPoint(x: 700, y: 100), size: size, in: visible)
        XCTAssertEqual(origin, NSPoint(x: 440, y: 108))
    }

    func testStaysInsideScreenAtBottomCorner() {
        let mouse = NSPoint(x: 1430, y: 30)
        let frame = NSRect(origin: FloatingPanel.origin(near: mouse, size: size, in: visible), size: size)
        XCTAssertTrue(visible.contains(frame))
    }

    func testClampsWhenNeitherAboveNorBelowFits() {
        let short = NSRect(x: 0, y: 0, width: 1440, height: 400)
        let origin = FloatingPanel.origin(near: NSPoint(x: 700, y: 200), size: size, in: short)
        XCTAssertEqual(origin.y, 20)
    }
}
