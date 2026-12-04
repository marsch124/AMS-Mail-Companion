import XCTest
@testable import MailCompanionCore

final class FilingRules017Tests: XCTestCase {
    let receipts = MailFolder(accountID: "a", path: "Receipts")
    let travel = MailFolder(accountID: "a", path: "Travel")
    let inbox = MailFolder(accountID: "a", path: "INBOX", role: .inbox)
    let sent = MailFolder(accountID: "a", path: "Sent", role: .sent)
    let otherAcc = MailFolder(accountID: "b", path: "Receipts")
    func mail(_ from: String, _ subject: String = "Hello", uid: UInt32 = 1, folder: String = "INBOX", days: Double = 0) -> MailMessage {
        MailMessage(accountID: "a", folderPath: folder, uid: uid, messageID: "m\(uid)\(folder)", subject: subject, from: Person(address: from),
                    date: Date(timeIntervalSince1970: 1_700_000_000 - days * 86400))
    }
    var folders: [MailFolder] { [inbox, receipts, travel, sent, otherAcc] }

    func testSuggestMostMailFirstNeverSystemFoldersAtMostThree() {
        let ms = [mail("shop@example.com", uid: 1, folder: "Receipts"), mail("shop@example.com", uid: 2, folder: "Receipts"),
                  mail("shop@example.com", uid: 3, folder: "Travel"), mail("shop@example.com", uid: 4, folder: "INBOX"),
                  mail("shop@example.com", uid: 5, folder: "Sent"), mail("shop@example.com", uid: 6, folder: "Receipts")]
        let s = FolderSuggestionRules.suggest(for: Person(address: "Shop@Example.com"), in: ms, folders: folders)
        XCTAssertEqual(s.map(\.path), ["Receipts", "Travel"])
    }
    func testSuggestDomainFallbackNotForBigProviders() {
        let ms = [mail("a@shop.example", uid: 1, folder: "Receipts")]
        XCTAssertEqual(FolderSuggestionRules.suggest(for: Person(address: "b@shop.example"), in: ms, folders: folders).map(\.path), ["Receipts"])
        let g = [mail("a@gmail.com", uid: 1, folder: "Receipts")]
        XCTAssertTrue(FolderSuggestionRules.suggest(for: Person(address: "b@gmail.com"), in: g, folders: folders).isEmpty)
        XCTAssertTrue(FolderSuggestionRules.suggest(for: Person(address: "shop@example.com"), in: [mail("shop@example.com", folder: "Receipts")], folders: [travel]).isEmpty)
    }
    func testPreviewCountAndNegate() {
        let r = FilingRule(match: .all, conditions: [RuleCondition(field: .from, words: "@example.com"),
                                                      RuleCondition(field: .subject, words: "newsletter", negate: true)], folderID: receipts.id)
        let ms = [mail("a@example.com", "Invoice 5", uid: 1), mail("a@example.com", "Weekly newsletter", uid: 2), mail("b@other.com", "Invoice", uid: 3)]
        XCTAssertEqual(FilingRules.previewCount(rule: r, inbox: ms).yes, 1)
        XCTAssertEqual(FilingRules.previewSubjects(rule: r, inbox: ms), ["Invoice 5"])
        let t = FilingRule(match: .all, conditions: [RuleCondition(field: .from, words: "@example.com"),
                                                      RuleCondition(field: .body, words: "refund", negate: true)], folderID: receipts.id)
        let c = FilingRules.previewCount(rule: t, inbox: ms)
        XCTAssertEqual(c.yes, 0); XCTAssertEqual(c.needsText, 2)
    }
    func testOnlyNegatedLinesRefused() {
        let r = FilingRule(match: .all, conditions: [RuleCondition(field: .subject, words: "newsletter invoice", negate: true)], folderID: receipts.id)
        XCTAssertNotNil(FilingRules.ruleRefusal(r, own: []))
        XCTAssertEqual(FilingRules.summary(of: r), "Subject does not have “newsletter invoice”")
    }
    func testNegateAndFromFolderCodingTolerant() throws {
        let old = #"{"id":"x","sender":"a@example.com","folderID":"a|Receipts"}"#.data(using: .utf8)!
        let r = try JSONDecoder().decode(FilingRule.self, from: old)
        XCTAssertNil(r.fromFolderID)
        let enc = String(data: try JSONEncoder().encode(r), encoding: .utf8)!
        XCTAssertFalse(enc.contains("fromFolderID"))
        let l = try JSONDecoder().decode(RuleCondition.self, from: #"{"id":"1","field":"from","words":"x"}"#.data(using: .utf8)!)
        XCTAssertFalse(l.negate)
        XCTAssertFalse(String(data: try JSONEncoder().encode(l), encoding: .utf8)!.contains("negate"))
    }
    func testRuleFromOtherFolder() {
        var r = FilingRule(sender: "shop@example.com", folderID: receipts.id); r.fromFolderID = travel.id
        let inInbox = mail("shop@example.com", uid: 1), inTravel = mail("shop@example.com", uid: 2, folder: "Travel")
        let p = FilingRules.plan(inbox: [inInbox], rules: [r], folders: folders, blocked: [], own: [], others: [inTravel])
        XCTAssertEqual(p.map(\.folder.path), ["Receipts"]); XCTAssertEqual(p[0].mails.map(\.uid), [2])      // the Inbox mail stays
        XCTAssertEqual(FilingRules.summary(of: r, fromFolderName: "Travel"), "In Travel: From “shop@example.com”")
        // never from Sent; never into the folder it sits in; blocked senders never
        var s = r; s.fromFolderID = sent.id
        XCTAssertTrue(FilingRules.plan(inbox: [], rules: [s], folders: folders, blocked: [], own: [], others: [mail("shop@example.com", folder: "Sent")]).isEmpty)
        var same = FilingRule(sender: "shop@example.com", folderID: travel.id); same.fromFolderID = travel.id
        XCTAssertTrue(FilingRules.plan(inbox: [], rules: [same], folders: folders, blocked: [], own: [], others: [inTravel]).isEmpty)
        XCTAssertTrue(FilingRules.plan(inbox: [], rules: [r], folders: folders, blocked: ["shop@example.com"], own: [], others: [inTravel]).isEmpty)
        // 200 newest per folder
        let many = (0..<250).map { mail("shop@example.com", uid: UInt32($0 + 10), folder: "Travel", days: Double($0)) }
        XCTAssertEqual(FilingRules.plan(inbox: [], rules: [r], folders: folders, blocked: [], own: [], others: many).first?.mails.count, 200)
    }
}
