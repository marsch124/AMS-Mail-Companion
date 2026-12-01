import XCTest

/// 0.6: the envelope in the menu bar opens the list of the newest Inbox mail.
final class MenuBarUITests: XCTestCase {
    func testEnvelopeOpensList() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()
        let envelope = app.descendants(matching: .any)["menubar-envelope"].firstMatch
        XCTAssertTrue(envelope.waitForExistence(timeout: 10))
        envelope.click()
        XCTAssertTrue(app.descendants(matching: .any)["menubar-list"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["menubar-open"].exists)
    }
}
