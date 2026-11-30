import XCTest
@testable import MailCompanionCore

final class FilingRulesTests: XCTestCase {
    let receipts = MailFolder(accountID: "a", path: "Receipts")
    let travel = MailFolder(accountID: "a", path: "Leisure/Travel 2027")
    let inbox = MailFolder(accountID: "a", path: "INBOX", role: .inbox)
    let trash = MailFolder(accountID: "a", path: "Trash", role: .trash)
    let other = MailFolder(accountID: "b", path: "Receipts")
    func mail(_ from: String, _ subject: String = "Hello", uid: UInt32 = 1, account: String = "a") -> MailMessage {
        MailMessage(accountID: account, folderPath: "INBOX", uid: uid, messageID: "m\(uid)", subject: subject, from: Person(address: from), date: Date())
    }
    var folders: [MailFolder] { [inbox, receipts, travel, trash, other] }

    func testFitsByAddressDomainAndSubject() {
        let r = FilingRule(sender: "shop@example.com", folderID: receipts.id)
        XCTAssertTrue(FilingRules.fits(r, mail("Shop@Example.com")))
        XCTAssertFalse(FilingRules.fits(r, mail("other@example.com")))
        XCTAssertTrue(FilingRules.fits(FilingRule(sender: "@example.com", folderID: receipts.id), mail("any@example.com")))
        let s = FilingRule(sender: "shop@example.com", subjectContains: " Invoice ", folderID: receipts.id)
        XCTAssertTrue(FilingRules.fits(s, mail("shop@example.com", "Your INVOICE no. 5")))
        XCTAssertFalse(FilingRules.fits(s, mail("shop@example.com", "Sale")))
        XCTAssertTrue(FilingRules.fits(FilingRule(sender: "shop@example.com", subjectContains: "  ", folderID: receipts.id), mail("shop@example.com", "Sale")))
    }
    func testFirstRuleWins() {
        let rules = [FilingRule(sender: "shop@example.com", subjectContains: "trip", folderID: travel.id),
                     FilingRule(sender: "@example.com", folderID: receipts.id)]
        let p = FilingRules.plan(inbox: [mail("shop@example.com", "Your trip", uid: 1), mail("shop@example.com", "Bill", uid: 2)],
                                 rules: rules, folders: folders, blocked: [], own: [])
        XCTAssertEqual(p.map(\.folder.name), ["Travel 2027", "Receipts"])
    }
    func testSkips() {
        let m = mail("shop@example.com")
        func plan(_ rule: FilingRule, blocked: [String] = [], skip: Set<String> = [], own: [String] = []) -> Int {
            FilingRules.plan(inbox: [m], rules: [rule], folders: folders, blocked: blocked, own: own, skip: skip).count
        }
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: receipts.id)), 1)
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: "a|Gone")), 0)          // folder gone
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: other.id)), 0)          // other account
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: trash.id)), 0)          // special folder
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: inbox.id)), 0)
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: receipts.id), blocked: ["@example.com"]), 0)
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: receipts.id), skip: [m.id]), 0)
        XCTAssertEqual(plan(FilingRule(sender: "shop@example.com", folderID: receipts.id), own: ["shop@example.com"]), 0)
    }
    func testRefusalWords() {
        XCTAssertEqual(FilingRules.refusal(of: "me@example.com", own: ["Me@example.com"]), "That is your own address.")
        XCTAssertNotNil(FilingRules.refusal(of: "@example.com", own: ["me@example.com"]))
        XCTAssertEqual(FilingRules.refusal(of: "@gmail.com", own: []), "Too many people use gmail.com — make rules for single addresses there instead.")
        XCTAssertNil(FilingRules.refusal(of: "anna@gmail.com", own: []))
    }
    func testReplacingAndRemoving() {
        let a = FilingRule(sender: "shop@example.com", folderID: receipts.id)
        let b = FilingRule(sender: "shop@example.com", folderID: travel.id)
        let c = FilingRule(sender: "shop@example.com", subjectContains: "trip", folderID: travel.id)
        var l = FilingRules.adding(b, to: FilingRules.adding(a, to: []))
        XCTAssertEqual(l, [b])
        l = FilingRules.adding(c, to: l)
        XCTAssertEqual(l.count, 2)
        XCTAssertEqual(FilingRules.removing(b, from: l), [c])
        XCTAssertEqual(FilingRules.title(of: FilingRule(sender: "@example.com", folderID: "x")), "Everyone at example.com")
    }
    func testQuietLine() {
        let one = [(folder: receipts, mails: [mail("a@example.com", uid: 1), mail("a@example.com", uid: 2), mail("a@example.com", uid: 3)])]
        XCTAssertEqual(FilingRules.line(for: one), "3 filed to Receipts")
        XCTAssertEqual(FilingRules.line(for: one + [(folder: travel, mails: [mail("b@example.com", uid: 4)])]), "3 filed to Receipts, 1 to Travel 2027")
        XCTAssertNil(FilingRules.line(for: []))
    }
}
