import XCTest
@testable import MailCompanionCore

final class LinkRulesTests: XCTestCase {
    func testBracketedAddressBecomesShortLink() {
        let p = LinkRules.parts("View comment\n( https://email.notification.example.so/c/eJwUzz3ur-QESF8z_abc )\nThanks")
        XCTAssertEqual(p.count, 3)
        XCTAssertEqual(p[0], .text("View comment\n"))
        guard case let .link(label, url) = p[1] else { return XCTFail() }
        XCTAssertEqual(label, "example.so ↗")
        XCTAssertEqual(url.host, "email.notification.example.so")
        XCTAssertEqual(p[2], .text("\nThanks"))
    }

    func testAddressBrokenOverLinesIsJoined() {
        let p = LinkRules.parts("Lisa posted a reply\n( https://mail.example.org/c/abc-\ndef-\nghi )\n to your post")
        guard case let .link(_, url) = p[1] else { return XCTFail() }
        XCTAssertEqual(url.absoluteString, "https://mail.example.org/c/abc-def-ghi")
        XCTAssertEqual(p.last, .text("\n to your post"))
    }

    func testLabels() {
        XCTAssertEqual(LinkRules.label(for: URL(string: "https://www.bbc.co.uk/news")!), "bbc.co.uk ↗")
        XCTAssertEqual(LinkRules.label(for: URL(string: "https://us02web.zoom.us/j/1")!), "zoom.us ↗")
    }

    func testPlainWordsStayAndPreviewLosesAddresses() {
        XCTAssertEqual(LinkRules.parts("See example.com tomorrow"), [.text("See example.com tomorrow")])
        XCTAssertEqual(PreviewRules.line("Join on Zoom: https://zoom.us/j/123 at 9"), "Join on Zoom: at 9")
    }

    func testQuestionNamesTheRealSiteBehindAClickCounter() {
        let url = URL(string: "https://c.vialoops.com/CL0/https:%2F%2Fdrime.cloud%2Fdocs%2F1%2F010001a2469b74ee/1/010001a2469b74ee-0ee635f3-815a/4inqmuql6_A4J3ZK-Dv1QUB5jOew52pHGyRKYP13t6eg=452")!
        let q = LinkRules.question(for: url)
        XCTAssertEqual(q.title, "Open vialoops.com?")                   // 0.21: always the site the browser really contacts
        XCTAssertTrue(q.detail.hasPrefix("Goes on to drime.cloud/docs/1/010001a2469b74ee"))
        XCTAssertFalse(q.careful)
        XCTAssertTrue(q.detail.contains("c.vialoops.com"))
        XCTAssertFalse(q.detail.contains("4inqmuql6"))
    }

    func testQuestionForAPlainLinkIsShort() {
        let q = LinkRules.question(for: URL(string: "https://www.bbc.co.uk/news/world?ocid=abc")!)
        XCTAssertEqual(q.title, "Open bbc.co.uk?")
        XCTAssertTrue(q.detail.hasPrefix("bbc.co.uk/news/world"))
    }
}
