import XCTest
@testable import MailCompanionCore

/// 0.21 lane "web": links, files, senders and the HTML readers. Invented names and addresses only.
final class Web021Tests: XCTestCase {
    func testLinkQuestionNamesTheSiteTheBrowserContacts() {
        let q = LinkRules.question(for: URL(string: "https://evil.example/https://paypal.com/x")!)
        XCTAssertEqual(q.title, "Open evil.example?")
        XCTAssertTrue(q.careful)
        XCTAssertTrue(q.detail.contains("evil.example") && q.detail.contains("paypal.com"))
        XCTAssertNotNil(LinkCheckRules.warning(text: nil, url: URL(string: "https://evil.example/https://paypal.com/x")!))
        XCTAssertEqual(LinkRules.question(for: URL(string: "https://paypal.com.evil.example/a")!).title, "Open evil.example?")
        XCTAssertNotNil(LinkCheckRules.warning(text: nil, url: URL(string: "https://login.paypal.com.evil.example/")!))
        XCTAssertNil(LinkCheckRules.warning(text: nil, url: URL(string: "https://apple.stackexchange.com/q/1")!))
    }

    func testNumbersInEverySpellingAndPlainHTTP() {
        for h in ["2130706433", "0x7f.1", "0177.0.0.1", "127.1", "192.168.4.7", "::1"] { XCTAssertTrue(DomainRules.isIPAddress(h), h) }
        for h in ["example.com", "1.example", "0x.example"] { XCTAssertFalse(DomainRules.isIPAddress(h), h) }
        XCTAssertEqual(DomainRules.ipv4Value("0x7f.1"), 0x7f00_0001)
        XCTAssertNotNil(LinkCheckRules.warning(text: nil, url: URL(string: "http://2130706433/")!))
        XCTAssertTrue(LinkCheckRules.warning(text: nil, url: URL(string: "http://shop.example/")!)?.reason.contains("not protected") == true)
        XCTAssertTrue(DomainRules.hasDisguisedLetters("p\u{0430}ypal.example"))
    }

    func testMailLinksOpenOnlyTheAddress() {
        let u = URL(string: "mailto:anna@example.com?subject=Hi&cc=eve@evil.example&bcc=x@evil.example&body=text&attach=/etc/hosts")!
        let q = LinkRules.question(for: u)
        XCTAssertEqual(q.title, "Write to anna@example.com?")
        XCTAssertTrue(q.detail.contains("hidden copy to x@evil.example") && q.detail.contains("a file"))
        XCTAssertEqual(LinkRules.safeToOpen(u).absoluteString, "mailto:anna@example.com?subject=Hi")
        XCTAssertEqual(LinkRules.safeToOpen(URL(string: "https://shop.example/")!).absoluteString, "https://shop.example/")
    }

    func testUnsubscribeNeverGoesToNumbersOrHomeNetworks() {
        let bad = "<https://192.168.1.1/u>, <https://localhost/u>, <https://router/u>, <https://0x7f.1/u>, <https://nas.local/u>"
        XCTAssertTrue(UnsubscribeRules.ways(header: bad, oneClick: true).isEmpty)
        let good = UnsubscribeRules.best(header: "<https://list.example.com/u?id=1>", oneClick: true)!
        XCTAssertEqual(UnsubscribeRules.destination(of: good), "list.example.com")
        XCTAssertFalse(UnsubscribeRules.mayFollowRedirect(from: URL(string: "https://list.example.com/u")!, to: URL(string: "https://other.example/")!))
        XCTAssertTrue(UnsubscribeRules.mayFollowRedirect(from: URL(string: "https://list.example.com/u")!, to: URL(string: "https://list.example.com/done")!))
    }

    func testParagonWordsCarryNoMarks() throws {
        let m = MailMessage(accountID: "a", folderPath: "INBOX", uid: 1, messageID: "<x@example.com>",
                            subject: "Invoice >2026-01-01 #urgent ! ~2h @done(x) a+b", from: Person(name: "!Shop @team", address: "shop@example.com"), date: Date())
        let url = ParagonLink.captureLink(for: m)
        XCTAssertFalse(url.absoluteString.contains("+"))
        let text = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value)
        let words = text.components(separatedBy: " [Open the mail]").first!
        XCTAssertTrue(words.hasPrefix("Invoice ›2026-01-01"))
        for mark in [">", "#", "@", "~", " ! "] { XCTAssertFalse(words.contains(mark), mark) }
        XCTAssertTrue(words.contains("a+b") && words.contains("— from Shop"))
    }

    func testRiskyFileKindsAndSafeNames() {
        for n in ["invoice.svg", "Invoice.url", "a.webloc", "x.one", "deck.ppsm"] { XCTAssertEqual(RiskyFileRules.check(n).risk, .caution, n) }
        for n in ["run.py", "a.applescript", "disk.vhdx", "x.prefpane", "x.jnlp", "lib.dylib", "photo\u{2067}gpj.exe", "doc\u{202D}.pdf"] {
            XCTAssertEqual(RiskyFileRules.check(n).risk, .danger, n)
        }
        let long = String(repeating: "a", count: 300) + ".pdf"
        XCTAssertEqual(AttachmentRules.safe(long).count, 120)
        XCTAssertTrue(AttachmentRules.safe(long).hasSuffix(".pdf"))
        XCTAssertEqual(AttachmentRules.safe("pay\u{202E}fdp.exe\n"), "payfdp.exe")
        XCTAssertEqual(AttachmentRules.safe("../a:b.txt"), "_a_b.txt")
    }

    func testSenderChecks() {
        XCTAssertNotNil(LookalikeRules.check(name: "Billing", address: "billing@paypal.evil.example"))
        XCTAssertNotNil(LookalikeRules.check(name: "Anna", address: "anna@p\u{0430}ypal.example"))
        let fake = NameSpoofRules.check(name: "Anna Berg", address: "anna.berg@freemail.example", known: ["anna@berg.example"], wroteToThisAddress: false)
        XCTAssertEqual(fake?.banner, "Looks like a fake sender: you know Anna Berg as anna@berg.example, but this mail came from anna.berg@freemail.example")
        XCTAssertNil(NameSpoofRules.check(name: "Anna Berg", address: "anna.berg@freemail.example", known: ["anna@berg.example"], wroteToThisAddress: true))
        XCTAssertNil(NameSpoofRules.check(name: "Anna", address: "a@x.example", known: ["anna@berg.example"], wroteToThisAddress: false))
        XCTAssertNil(NameSpoofRules.check(name: "Anna Berg", address: "anna@mail.berg.example", known: ["anna@berg.example"], wroteToThisAddress: false))
        XCTAssertEqual(SenderProofRules.failed("mx.google.com; dkim=pass header.i=@x.example; spf=pass; dmarc=fail (p=REJECT)"), true)
        XCTAssertEqual(SenderProofRules.failed("mx.google.com; dkim=none; spf=softfail smtp.mailfrom=x.example"), true)
        XCTAssertEqual(SenderProofRules.failed("mx.google.com; dkim=pass; spf=fail; dmarc=pass"), false)
        XCTAssertNil(SenderProofRules.failed(nil))
        // The user's own server writes at the top; a false "pass" further down with the same checker's name is ignored.
        let auth = EngineHeaders.authResults(from: [("Authentication-Results", "mx.google.com; dmarc=fail"), ("Authentication-Results", "mx.google.com; dmarc=pass"),
                                                    ("Authentication-Results", "spf.icloud.com; spf=pass")])
        XCTAssertEqual(auth, "mx.google.com; dmarc=fail\nspf.icloud.com; spf=pass")
    }

    func testReplyHeadersCannotAddLines() {
        let h = EngineHeaders.threadingHeaders(inReplyTo: "<a@x.example>\r\nBcc: eve@evil.example", references: ["<r1@x.example>", "<r\n2@x.example>"])
        XCTAssertFalse(h.values.joined().contains("\r") || h.values.joined().contains("\n") || h.values.joined().contains(" Bcc"))
        XCTAssertEqual(h["References"]?.components(separatedBy: " ").count, 3)
        let many = (0..<200).map { "<id\($0)@x.example>" }
        let r = EngineHeaders.threadingHeaders(inReplyTo: nil, references: many)["References"]!
        XCTAssertLessThanOrEqual(r.count, 1900)
        XCTAssertTrue(r.hasPrefix("<id0@x.example>") && r.hasSuffix("<id199@x.example>"))
    }

    func testStoreKeepsReplyToAndChecksAndKnowsNames() throws {
        let s = try SQLiteStore.inMemory()
        func m(_ uid: UInt32, _ from: Person, to: [Person] = [], replyTo: String? = nil, auth: String? = nil) -> MailMessage {
            MailMessage(accountID: "a", folderPath: "INBOX", uid: uid, messageID: "<\(uid)@x.example>", threadID: "t\(uid)", subject: "s",
                        from: from, to: to, date: Date(), replyTo: replyTo, authResults: auth)
        }
        let me = Person(name: "Me", address: "me@home.example"), anna = Person(name: "Anna Berg", address: "anna@berg.example")
        try s.save(messages: [m(1, anna), m(2, me, to: [anna]), m(3, Person(name: "Anna Berg", address: "anna.b@freemail.example"), replyTo: "x@evil.example", auth: "mx.google.com; dmarc=fail")])
        let back = try XCTUnwrap(s.conversation(threadID: "t3")?.messages.first)
        XCTAssertEqual(back.replyTo, "x@evil.example"); XCTAssertEqual(back.authResults, "mx.google.com; dmarc=fail")
        let h = try s.senderHistory(name: "Anna Berg", address: "anna.b@freemail.example")
        XCTAssertEqual(h, SenderHistory(otherAddresses: ["anna@berg.example"], wroteToThisAddress: false))
        try s.save(messages: [m(3, Person(name: "Anna Berg", address: "anna.b@freemail.example"))])     // a later summary without them keeps them
        XCTAssertEqual(try s.conversation(threadID: "t3")?.messages.first?.authResults, "mx.google.com; dmarc=fail")
    }

    func testCraftedHTMLIsReadFast() {
        let styles = String(repeating: "<style", count: 50_000) + "<p>end</p>"
        let links = String(repeating: "<a href=x>", count: 50_000)
        let mixed = String(repeating: "<div class=x <hr <!-- <script ", count: 20_000)
        let start = Date()
        _ = EngineText.plainText(fromHTML: styles); _ = EngineText.plainText(fromHTML: links); _ = EngineText.plainText(fromHTML: mixed)
        _ = QuoteFolder.splitHTML(styles); _ = QuoteFolder.splitHTML(links); _ = QuoteFolder.splitHTML(mixed)
        _ = LinkCheckRules.anchors(inHTML: links); _ = LinkCheckRules.anchors(inHTML: styles)
        _ = LinkCheckRules.warning(clicked: URL(string: "https://shop.example/")!, html: links)
        XCTAssertLessThan(Date().timeIntervalSince(start), 1.0)
        // Normal mail still reads as before.
        XCTAssertEqual(EngineText.plainText(fromHTML: "<html><head><title>T</title><style>p{}</style></head><body><p>Hi<br>there</p><!-- x --><ul><li>one</li></ul></body></html>"),
                       "Hi\nthere\n\n- one")
        let split = QuoteFolder.splitHTML("<p>New words</p><hr><b>From:</b> Anna<p>old</p>")
        XCTAssertEqual(split.fresh, "<p>New words</p>")
        XCTAssertNotNil(QuoteFolder.splitHTML("<p>Yes</p><div class=\"gmail_quote\">old</div>").quoted)
        XCTAssertTrue(EngineText.plainText(fromHTML: String(repeating: "x", count: EngineText.htmlLimit + 10)).hasSuffix(EngineText.cutNote))
    }
}
