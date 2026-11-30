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

    func testOwnAddressesAndBigProvidersAreNeverBlockedAsAWhole() {
        let own = ["anna@berg.example", "anna.berg@icloud.com"]
        XCTAssertNotNil(BlockRules.refusal(of: "anna@berg.example", own: own))
        XCTAssertNotNil(BlockRules.refusal(of: "@berg.example", own: own))
        XCTAssertNotNil(BlockRules.refusal(of: "@gmail.com", own: []))
        XCTAssertNil(BlockRules.refusal(of: "news@gmail.com", own: own))
        XCTAssertNil(BlockRules.refusal(of: "@offers.example.com", own: own))
        XCTAssertEqual(BlockRules.usable(["@icloud.com", "news@example.com"], own: own), ["news@example.com"])
    }

    func testUnsubscribeMailGoesToOneCleanAddressOnly() {
        XCTAssertNil(UnsubscribeRules.best(header: "<mailto:a@example.com,b@example.com>", oneClick: nil))
        XCTAssertNil(UnsubscribeRules.best(header: "<mailto:a@example.com%0D%0ABcc:b@example.com>", oneClick: nil))
        guard case let .mail(to, subject, _)? = UnsubscribeRules.best(header: "<mailto:leave@example.com?subject=stop%0D%0ABcc:%20x@example.com>", oneClick: nil) else { return XCTFail() }
        XCTAssertEqual(to, "leave@example.com"); XCTAssertFalse(subject.contains("\n")); XCTAssertFalse(subject.contains("\r"))
    }
}
