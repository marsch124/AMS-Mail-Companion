import XCTest

/// 0.10: one screen test for the iPhone app — finds things by their identifier (invented mail, --demo).
final class MobileScreenTests: XCTestCase {
    func testListMailAndWrite() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["conversation-list"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["go-through"].exists)
        app.buttons["write"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["compose-send"].waitForExistence(timeout: 5))
    }

    /// 0.11: a mail's file opens in Quick Look (the invented Nordic Rail ticket).
    func testFileOpens() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--picture", "files"]
        app.launch()
        let row = app.buttons["file-row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        // Quick Look is up: its Share button shows, and the row is covered.
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 10))
    }
}
