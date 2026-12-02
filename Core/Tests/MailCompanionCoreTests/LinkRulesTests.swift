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
}
