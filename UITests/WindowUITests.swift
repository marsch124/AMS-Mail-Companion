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
