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
}
