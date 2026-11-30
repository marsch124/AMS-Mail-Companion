import XCTest
@testable import MailCompanionCore

final class WindowRulesTests: XCTestCase {
    func testStartSizes() {
        let a = WindowRules.startSize(visibleWidth: 1312, visibleHeight: 820)
        XCTAssertEqual(a.width, 1181); XCTAssertEqual(a.height, 754)
        let b = WindowRules.startSize(visibleWidth: 2560, visibleHeight: 1415)
        XCTAssertEqual(b.width, 1440); XCTAssertEqual(b.height, 900)
        let c = WindowRules.startSize(visibleWidth: 1000, visibleHeight: 600)
        XCTAssertEqual(c.width, 900); XCTAssertEqual(c.height, 552)
        let d = WindowRules.startSize(visibleWidth: 800, visibleHeight: 500)
        XCTAssertEqual(d.width, 900); XCTAssertEqual(d.height, 520)
    }
    func testNarrowWindowShrinksListBeforeConversation() {
        let w = WindowRules.columnWidths(folder: 210, list: 340, available: 900, foldersHidden: false)
        XCTAssertEqual(w.folder, 210); XCTAssertEqual(w.list, 310)   // 900 - 380 - 210
        let tight = WindowRules.columnWidths(folder: 320, list: 520, available: 800, foldersHidden: false)
        XCTAssertEqual(tight.list, 260); XCTAssertEqual(tight.folder, 160)
        let roomy = WindowRules.columnWidths(folder: 210, list: 340, available: 1400, foldersHidden: false)
        XCTAssertEqual(roomy.list, 340)
        let hidden = WindowRules.columnWidths(folder: 210, list: 340, available: 900, foldersHidden: true)
        XCTAssertEqual(hidden.folder, 0); XCTAssertEqual(hidden.list, 340)
    }
    func testDragLimits() {
        XCTAssertEqual(WindowRules.dragged(900, range: WindowRules.listRange, other: 210, available: 1000), 410)
        XCTAssertEqual(WindowRules.dragged(10, range: WindowRules.folderRange, other: 340, available: 1400), 160)
    }
}
