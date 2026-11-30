import XCTest
@testable import MailCompanionCore

final class GoThroughRulesTests: XCTestCase {
    func testHandleSkipAndEnd() {
        var r = GoThroughRules(ids: ["a", "b", "c", "d"], startID: "b")
        XCTAssertEqual(r.current, "b")
        XCTAssertEqual(r.progressWords(folder: "Inbox"), "Go through · Inbox · 2 of 4")
        r.advance(afterListChangedTo: ["a", "c", "d"])      // b put away
        XCTAssertEqual(r.current, "c"); XCTAssertEqual(r.handled, 1)
        XCTAssertEqual(r.progressWords(folder: "Inbox"), "Go through · Inbox · 3 of 4")
        r.skip(); XCTAssertEqual(r.current, "d"); XCTAssertEqual(r.skipped, 1)
        r.back(); XCTAssertEqual(r.current, "c")
        r.skip(); r.skip()
        XCTAssertTrue(r.isDone)
        XCTAssertEqual(r.summaryWords, "You handled 1 conversation · 3 skipped")
    }
    func testLastHandledIsDoneAndEmptyStart() {
        var r = GoThroughRules(ids: ["a"])
        r.advance(afterListChangedTo: [])
        XCTAssertTrue(r.isDone); XCTAssertEqual(r.summaryWords, "You handled 1 conversation")
        XCTAssertTrue(GoThroughRules(ids: []).isDone)
    }
    func testMovedCountsJumpsForward() {
        var r = GoThroughRules(ids: ["a", "b", "c"])
        r.moved(to: "c"); XCTAssertEqual(r.skipped, 2); r.moved(to: "b"); XCTAssertEqual(r.skipped, 2); XCTAssertEqual(r.position, 1)
    }
}
