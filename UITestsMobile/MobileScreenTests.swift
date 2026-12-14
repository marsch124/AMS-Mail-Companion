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

    /// 0.22: the Safety check page shows its three rows, and the backup row offers Save now.
    func testSafetyCheck() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--picture", "safety-check"]
        app.launch()
        XCTAssertTrue(app.staticTexts["safety-check-summary"].waitForExistence(timeout: 10))
        for part in ["lock", "passwords", "backup"] { XCTAssertTrue(app.descendants(matching: .any)["safety-check-\(part)"].exists, part) }
        let save = app.buttons["safety-check-backup-fix"]
        XCTAssertTrue(save.exists)
        save.tap()
        XCTAssertTrue(app.descendants(matching: .any)["backup-password-sheet"].waitForExistence(timeout: 5))
    }
}
