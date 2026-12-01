import XCTest
@testable import MailCompanionCore

final class PreviewRulesTests: XCTestCase {
    func testLineFlattensAndCuts() {
        XCTAssertEqual(PreviewRules.line("  Hi Anna,\n\n  see you\tat seven.  "), "Hi Anna, see you at seven.")
        XCTAssertEqual(PreviewRules.line(String(repeating: "a ", count: 500)).count, 240)
        XCTAssertEqual(PreviewRules.line("\n \n"), "")
    }
}
