import XCTest
@testable import MailCompanionCore

final class BlockRulesTests: XCTestCase {
    func testNormaliseAndMatch() {
        XCTAssertEqual(BlockRules.normalise("  News@Example.com "), "news@example.com")
        XCTAssertEqual(BlockRules.normalise("Example.com"), "@example.com")
        XCTAssertEqual(BlockRules.normalise("Harbour <Harbour-News@Example.com>"), "harbour-news@example.com")
        XCTAssertNil(BlockRules.normalise("nonsense")); XCTAssertNil(BlockRules.normalise("a@b@c.com"))
        XCTAssertTrue(BlockRules.isBlocked("News@example.com", by: ["news@example.com"]))
        XCTAssertTrue(BlockRules.isBlocked("anyone@example.com", by: ["@example.com"]))
        XCTAssertFalse(BlockRules.isBlocked("anyone@sub.example.com", by: ["@example.com"]))
    }
    func testAddWithoutDuplicatesAndRemove() {
        var l = BlockRules.adding("A@example.com", to: [])
        l = BlockRules.adding("a@example.com", to: l); l = BlockRules.adding("junk", to: l)
        XCTAssertEqual(l, ["a@example.com"])
        XCTAssertEqual(BlockRules.removing("a@example.com", from: l), [])
        XCTAssertEqual(BlockRules.title(of: "@example.com"), "Everyone at example.com")
    }
    func testUnsubscribeWaysAndOrder() {
        let h = "<mailto:leave@example.com?subject=stop%20please&body=bye>, <https://example.com/u/abc>, <ftp://x.example/a>, <javascript:alert(1)>"
        let url = URL(string: "https://example.com/u/abc")!
        XCTAssertEqual(UnsubscribeRules.ways(header: h, oneClick: true), [.oneClick(url), .mail(to: "leave@example.com", subject: "stop please", body: "bye")])
        XCTAssertEqual(UnsubscribeRules.ways(header: h, oneClick: nil), [.mail(to: "leave@example.com", subject: "stop please", body: "bye"), .web(url)])
        XCTAssertNil(UnsubscribeRules.best(header: "<ftp://x.example>", oneClick: true))
        XCTAssertNil(UnsubscribeRules.best(header: nil, oneClick: nil))
    }
    func testDemoNewsletterCanBeUnsubscribedAndBlocked() {
        let news = Demo.messages().map(\.0).filter { $0.from.address == "harbour-news@example.com" }
        XCTAssertGreaterThanOrEqual(news.count, 2)
        if case .oneClick = UnsubscribeRules.best(in: news.reversed()) {} else { XCTFail("expected one click") }
        XCTAssertEqual(BlockRules.blockedMails(in: news, by: ["@example.com"]).count, news.count)
    }
}
