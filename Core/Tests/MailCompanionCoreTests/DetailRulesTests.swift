import XCTest
@testable import MailCompanionCore

final class DetailRulesTests: XCTestCase {
    func testFindsAmountsAndADate() {
        let t = "The invoice of 1 250,00 kr is due on 5 December 2026. Please pay $45.50 or EUR 12."
        let hits = DetailRules.hits(in: t)
        let amounts = hits.compactMap { h -> String? in if case .amount(let s) = h.kind { return s }; return nil }
        XCTAssertEqual(amounts, ["1 250,00 kr", "$45.50", "EUR 12"])
        XCTAssertEqual(hits.filter { if case .date = $0.kind { return true }; return false }.count, 1)
    }
    func testPlainNumbersAndWordsAreLeftAlone() {
        XCTAssertTrue(DetailRules.hits(in: "Room 12 on floor 3, see you in May, call 08 123 456").allSatisfy { if case .date = $0.kind { return false }; return false })
        XCTAssertTrue(DetailRules.hits(in: "Version 2.3 has 4 new things").isEmpty)
    }
    func testLinkRoundTrip() {
        let k = DetailRules.Kind.amount("45 kr")
        XCTAssertEqual(DetailRules.url(for: k).flatMap(DetailRules.kind(of:)), k)
        let d = DetailRules.Kind.date(Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(DetailRules.url(for: d).flatMap(DetailRules.kind(of:)), d)
    }
}
