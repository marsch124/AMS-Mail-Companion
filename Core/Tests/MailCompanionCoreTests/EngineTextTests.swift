import XCTest
@testable import MailCompanionCore

final class EngineTextTests: XCTestCase {
    func testHTMLBecomesPlainTextWithLineBreaks() {
        let html = "<html><head><style>p{color:red}</style><title>x</title></head><body><script>alert(1)</script><p>Hi&nbsp;Anna,</p><p>Tea &amp; cake at 9&#58;00?<br>Bring the <b>book</b>.</p><ul><li>One</li><li>Two</li></ul><!-- hidden --></body></html>"
        XCTAssertEqual(EngineText.plainText(fromHTML: html), "Hi Anna,\nTea & cake at 9:00?\nBring the book.\n\n- One\n- Two")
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
}
