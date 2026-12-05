import XCTest
@testable import MailCompanionCore

final class EngineTextTests: XCTestCase {
    func testHTMLBecomesPlainTextWithLineBreaks() {
        let html = "<html><head><style>p{color:red}</style><title>x</title></head><body><script>alert(1)</script><p>Hi&nbsp;Anna,</p><p>Tea &amp; cake at 9&#58;00?<br>Bring the <b>book</b>.</p><ul><li>One</li><li>Two</li></ul><!-- hidden --></body></html>"
        XCTAssertEqual(EngineText.plainText(fromHTML: html), "Hi Anna,\nTea & cake at 9:00?\nBring the book.\n\n- One\n- Two")
    }
    func testHTMLSourceInATextPartBecomesReadable() {
        let src = "<!DOCTYPE html PUBLIC '-//W3C//DTD XHTML 1.0 Strict//EN' 'x.dtd'>\n<html>\n<head>\n<meta name='viewport' content='width=device-width'>\n<title></title>\n<style type='text/css'>\nbody { margin: 0; }\n</style>\n</head>\n<body><table><tr><td>Your hub is ready</td></tr></table><p>Hi Martin,</p></body></html>"
        XCTAssertTrue(EngineText.looksLikeHTMLSource(src))
        XCTAssertEqual(MailBody(text: src).text, "Your hub is ready\n\nHi Martin,")
    }
    func testPlainMailMentioningATagStaysAsWritten() {
        let t = "Use the <b> tag for bold.\nSee you."
        XCTAssertFalse(EngineText.looksLikeHTMLSource(t))
        XCTAssertEqual(MailBody(text: t).text, t)
    }
    func testEntitiesNumericAndNamed() {
        XCTAssertEqual(EngineText.decodeEntities("K&auml;se &#x4F;K &euro;5 &unknown; &#228;"), "Käse OK €5 &unknown; ä")
    }
    func testPreviewCutsQuotesAndLength() {
        XCTAssertEqual(EngineText.preview(fromText: "Lovely.\nSee you.\n\n> old words"), "Lovely. See you.")
        XCTAssertEqual(EngineText.preview(fromText: String(repeating: "word ", count: 100), maxLength: 12), "word word wo…")
    }
    func testAttachmentDetection() {
        XCTAssertTrue(EngineText.isAttachment(contentType: "application/pdf", disposition: "attachment", filename: "a.pdf", contentID: nil))
        XCTAssertTrue(EngineText.isAttachment(contentType: "application/pdf", disposition: nil, filename: nil, contentID: nil))
        XCTAssertFalse(EngineText.isAttachment(contentType: "text/plain; charset=utf-8", disposition: nil, filename: nil, contentID: nil))
        XCTAssertFalse(EngineText.isAttachment(contentType: "text/html", disposition: nil, filename: nil, contentID: nil))
        XCTAssertFalse(EngineText.isAttachment(contentType: "image/png", disposition: "inline", filename: "logo.png", contentID: "<c1>"))
        XCTAssertFalse(EngineText.isAttachment(contentType: "multipart/alternative", disposition: nil, filename: nil, contentID: nil))
    }
    func testFolderRolesFromMarksAndNames() {
        XCTAssertEqual(EngineFolders.role(path: "INBOX", delimiter: "/", special: []), .inbox)
        XCTAssertEqual(EngineFolders.role(path: "Sent Messages", delimiter: "/", special: []), .sent)
        XCTAssertEqual(EngineFolders.role(path: "Deleted Messages", delimiter: "/", special: []), .trash)
        XCTAssertEqual(EngineFolders.role(path: "[Gmail]/All Mail", delimiter: "/", special: ["all"]), .archive)
        XCTAssertEqual(EngineFolders.role(path: "[Gmail]/Spam", delimiter: "/", special: []), .junk)
        XCTAssertEqual(EngineFolders.role(path: "Mine/Sent", delimiter: "/", special: []), .other)   // only top level names count
        XCTAssertEqual(EngineFolders.role(path: "Receipts", delimiter: ".", special: ["sent"]), .sent) // the server's mark wins
    }
    func testEachRoleGoesToOneFolder() {
        let f = EngineFolders.folders(accountID: "a", entries: [
            (path: "Sent", delimiter: "/", special: []), (path: "Sent Items", delimiter: "/", special: ["sent"]), (path: "Trash", delimiter: "/", special: [])])
        XCTAssertEqual(f.map(\.role), [.other, .sent, .trash])
    }

    func testUnsubscribeHeadersAreUnfoldedAndOptional() {
        let h = ["list-unsubscribe": "<https://news.example.com/u?id=1>,\r\n <mailto:off@news.example.com>", "List-Unsubscribe-Post": "List-Unsubscribe=One-Click"]
        let r = EngineHeaders.unsubscribe(from: h)
        XCTAssertEqual(r.value, "<https://news.example.com/u?id=1>, <mailto:off@news.example.com>")
        XCTAssertEqual(r.oneClick, true)
        let none = EngineHeaders.unsubscribe(from: ["subject": "x"])
        XCTAssertNil(none.value); XCTAssertNil(none.oneClick)
        XCTAssertNil(EngineHeaders.unsubscribe(from: ["list-unsubscribe": "  "]).value)
        XCTAssertNil(EngineHeaders.unsubscribe(from: ["list-unsubscribe": "<mailto:a@b.example>", "list-unsubscribe-post": "something else"]).oneClick)
    }

    func testFromLine() {
        XCTAssertEqual(EngineHeaders.fromLine(personName: "Anna Berg", address: "anna@example.com"), "Anna Berg <anna@example.com>")
        XCTAssertEqual(EngineHeaders.fromLine(personName: "  ", address: "anna@example.com"), "anna@example.com")
        XCTAssertEqual(EngineHeaders.fromLine(personName: nil, address: "anna@example.com"), "anna@example.com")
        XCTAssertEqual(EngineHeaders.fromLine(personName: "Berg, Anna", address: "anna@example.com"), "\"Berg, Anna\" <anna@example.com>")
        XCTAssertEqual(EngineHeaders.senderName(personName: "Anna\r\nBcc: x@example.com"), "Anna  Bcc: x@example.com") // never a second header line
    }

    func testConnectionSecurityFromThePort() {
        XCTAssertEqual(ConnectionSecurity.forPort(993, implicitTLSPort: 993), .tlsFromStart)
        XCTAssertEqual(ConnectionSecurity.forPort(143, implicitTLSPort: 993), .upgradeRequired)
        XCTAssertEqual(ConnectionSecurity.forPort(587, implicitTLSPort: 465), .upgradeRequired)
        XCTAssertEqual(ConnectionSecurity.forPort(465, implicitTLSPort: 465), .tlsFromStart)
        XCTAssertTrue(ConnectionSecurity.isLoopback(host: "127.0.0.1")); XCTAssertFalse(ConnectionSecurity.isLoopback(host: "imap.mail.me.com"))
    }
}
