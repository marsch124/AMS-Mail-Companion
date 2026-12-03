import XCTest

final class WindowUITests: XCTestCase {
    func testOpenConversationAndMove() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()
        let list = app.descendants(matching: .any)["conversation-list"]
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        list.staticTexts["Boat trip in June"].firstMatch.click()
        XCTAssertTrue(app.staticTexts["4 messages, 3 people"].waitForExistence(timeout: 5))
        app.buttons["action-move"].click()
        let field = app.textFields["move-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("tra")
        XCTAssertTrue(app.staticTexts["Travel 2027"].waitForExistence(timeout: 5))
    }
}

final class FileSenderKeyUITests: XCTestCase {
    /// ⇧M opens the "Always file" box for the mail that is open — the selection must not move.
    func testShiftMKeepsTheSelectedMail() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()
        let list = app.descendants(matching: .any)["conversation-list"]
        XCTAssertTrue(list.waitForExistence(timeout: 10))
        list.staticTexts["Boat trip in June"].firstMatch.click()
        XCTAssertTrue(app.staticTexts["4 messages, 3 people"].waitForExistence(timeout: 5))
        app.typeKey("m", modifierFlags: .shift)
        sleep(1)
        for i in 0..<12 { let r = app.descendants(matching: .any)["conversation-row-\(i)"]; if r.exists { print("ROWLABEL", i, r.label.prefix(40)) } }
        XCTAssertTrue(app.staticTexts["4 messages, 3 people"].exists, "the open mail changed after the key")
    }
}
