import XCTest
@testable import MailCompanionCore

/// 0.11: a mail's files on the iPhone — symbol by type, size in words, a safe place in the caches folder.
final class AttachmentRulesTests: XCTestCase {
    func testSymbolSizeAndSafePath() {
        func f(_ name: String, _ type: String) -> MailAttachment { MailAttachment(id: "2", filename: name, mimeType: type, size: 48_000) }
        XCTAssertEqual(AttachmentRules.symbol(for: f("Ticket.pdf", "application/octet-stream")), "doc.richtext")
        XCTAssertEqual(AttachmentRules.symbol(for: f("IMG_1.HEIC", "image/heic")), "photo")
        XCTAssertEqual(AttachmentRules.symbol(for: f("invite.ics", "text/calendar")), "calendar")
        XCTAssertEqual(AttachmentRules.symbol(for: f("plan.xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")), "tablecells")
        XCTAssertEqual(AttachmentRules.symbol(for: f("x.bin", "application/octet-stream")), "doc")
        XCTAssertFalse(AttachmentRules.sizeWords(48_000).isEmpty)
        let path = AttachmentRules.cachePath(messageID: "demo-gmail/INBOX/1", attachment: f("../a/b:c.pdf", "application/pdf"))
        XCTAssertEqual(path.components(separatedBy: "/").count, 4)
        XCTAssertFalse(path.contains(".."))
        XCTAssertTrue(Demo.pdf(title: "Ticket Oslo–Bergen.pdf").starts(with: Data("%PDF".utf8)))
    }
}
