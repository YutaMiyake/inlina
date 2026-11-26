import XCTest
@testable import inlina

final class WordDiffTests: XCTestCase {
    func testMarksReplacedWord() {
        XCTAssertEqual(WordDiff.diff("I has a pen", "I have a pen"), [
            DiffSegment(kind: .unchanged, text: "I "),
            DiffSegment(kind: .removed, text: "has"),
            DiffSegment(kind: .inserted, text: "have"),
            DiffSegment(kind: .unchanged, text: " a pen"),
        ])
    }

    func testIdenticalTextIsOneUnchangedSegment() {
        XCTAssertEqual(WordDiff.diff("same text", "same text"), [DiffSegment(kind: .unchanged, text: "same text")])
    }

    func testJapaneseDiffsPerCharacter() {
        XCTAssertEqual(WordDiff.diff("今日は晴れ", "今日は雨"), [
            DiffSegment(kind: .unchanged, text: "今日は"),
            DiffSegment(kind: .removed, text: "晴れ"),
            DiffSegment(kind: .inserted, text: "雨"),
        ])
    }

    func testRemovedAndInsertedTextRebuildBothSides() {
        let original = "Please review the the PR when you have time."
        let revised = "Could you review the PR when you have a moment?"
        let segments = WordDiff.diff(original, revised)
        XCTAssertEqual(segments.filter { $0.kind != .inserted }.map(\.text).joined(), original)
        XCTAssertEqual(segments.filter { $0.kind != .removed }.map(\.text).joined(), revised)
    }
}
