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
    func testSubjectOnlyRule() {
        let r = FilingRule(sender: "", subjectContains: "Boat trip", folderID: travel.id)
        XCTAssertTrue(FilingRules.fits(r, mail("anyone@example.com", "Re: BOAT TRIP in May")))
        XCTAssertTrue(FilingRules.fits(r, mail("other@example.org", "boat trip")))
        XCTAssertFalse(FilingRules.fits(r, mail("anyone@example.com", "Boat sale")))
        XCTAssertEqual(FilingRules.title(of: r), "Any sender")
        let p = FilingRules.plan(inbox: [mail("anyone@example.com", "Boat trip", uid: 1), mail("me@example.com", "Boat trip", uid: 2)],
                                 rules: [r], folders: folders, blocked: [], own: ["me@example.com"])
        XCTAssertEqual(p.map(\.mails.count), [1])                    // never your own mail
        XCTAssertEqual(p.first?.mails.first?.from.address, "anyone@example.com")
        // a subject rule without enough words files nothing
        let thin = FilingRule(sender: "", subjectContains: "re: a", folderID: travel.id)
        XCTAssertFalse(FilingRules.fits(thin, mail("anyone@example.com", "re: a")))
        XCTAssertTrue(FilingRules.plan(inbox: [mail("anyone@example.com", "re: a")], rules: [thin], folders: folders, blocked: [], own: []).isEmpty)
        XCTAssertFalse(FilingRules.fits(FilingRule(sender: "", folderID: travel.id), mail("anyone@example.com", "Hello")))
    }
    func testSubjectRefusalAndAdding() {
        let no = "Type a few more words of the subject — this would catch too much mail."
        XCTAssertEqual(FilingRules.subjectRefusal(""), no)
        XCTAssertEqual(FilingRules.subjectRefusal("Re: Fwd:"), no)
        XCTAssertEqual(FilingRules.subjectRefusal("the and for you"), no)
        XCTAssertEqual(FilingRules.subjectRefusal("Re: ok"), no)             // 2 letters
        XCTAssertNil(FilingRules.subjectRefusal("Re: Invoice"))
        XCTAssertNil(FilingRules.subjectRefusal("Weekly report"))
        XCTAssertEqual(FilingRules.cleanSubject("Re: Fwd: Weekly report"), "Weekly report")
        let a = FilingRule(sender: "", subjectContains: "Weekly report", folderID: receipts.id)
        let b = FilingRule(sender: "", subjectContains: "weekly report ", folderID: travel.id)
        let c = FilingRule(sender: "", subjectContains: "Invoice", folderID: travel.id)
        XCTAssertEqual(FilingRules.adding(b, to: FilingRules.adding(a, to: [])), [b])
        XCTAssertEqual(FilingRules.adding(c, to: [a]).count, 2)
        XCTAssertFalse(FilingRules.hasRule(for: "shop@example.com", in: [a]))
    }
    func testFullPathIncludesTheFolder() {
        let f = MailFolder(accountID: "a", path: "03 Home/02 IT/SW")
        XCTAssertEqual(FolderMatcher.fullPathLabel(f, accountName: "iCloud"), "iCloud · 03 Home · 02 IT · SW")
    }

    func testSubjectOnlyRulesMatchWholeWordsAndNeedFourLetters() {
        XCTAssertTrue(FilingRules.wholeWords("tax return", in: "Re: Your TAX return 2026"))
        XCTAssertFalse(FilingRules.wholeWords("app", in: "Happy news from Apple"))
        XCTAssertFalse(FilingRules.wholeWords("tax", in: "Taxi booked"))
        XCTAssertFalse(FilingRules.wholeWords("return tax", in: "tax return"))
        XCTAssertNotNil(FilingRules.subjectRefusal("app"))
        XCTAssertNil(FilingRules.subjectRefusal("berth"))
    }

    // 0.9: several lines, all / any, comma choices, mail text.
    func full(_ from: String, to: String = "me@home.example", _ subject: String, uid: UInt32 = 1) -> MailMessage {
        MailMessage(accountID: "a", folderPath: "INBOX", uid: uid, messageID: "m\(uid)", subject: subject,
                    from: Person(name: "Harbour Shop", address: from), to: [Person(address: to)], date: Date())
    }
    func testAllLinesMustFit() {
        let r = FilingRule(match: .all, conditions: [RuleCondition(field: .from, words: "shop@example.com"),
                                                     RuleCondition(field: .subject, words: "invoice"),
                                                     RuleCondition(field: .body, words: "order 1234")], folderID: receipts.id)
        let m = full("shop@example.com", "Your invoice")
        XCTAssertEqual(FilingRules.fit(r, m, text: nil), .needsText)
        XCTAssertEqual(FilingRules.fit(r, m, text: "Thanks for Order 1234!"), .yes)
        XCTAssertEqual(FilingRules.fit(r, m, text: "Thanks for order 12345"), .no)          // whole words only
        XCTAssertEqual(FilingRules.fit(r, full("shop@example.com", "Sale"), text: nil), .no)  // decided without the text
    }
    func testAnyLineAndCommaChoices() {
        let r = FilingRule(match: .any, conditions: [RuleCondition(field: .from, words: "anna@example.com, @shop.example"),
                                                     RuleCondition(field: .subject, words: "boarding pass")], folderID: travel.id)
        XCTAssertTrue(FilingRules.fits(r, full("x@shop.example", "Hi")))
        XCTAssertTrue(FilingRules.fits(r, full("bob@else.example", "Your boarding pass")))
        XCTAssertFalse(FilingRules.fits(r, full("bob@else.example", "Hi")))
        let to = FilingRule(match: .all, conditions: [RuleCondition(field: .to, words: "@club.example"), RuleCondition(field: .from, words: "harbour")], folderID: travel.id)
        XCTAssertTrue(FilingRules.fits(to, full("news@x.example", to: "me@club.example", "Hi")))      // name has "Harbour"
    }
    func testRuleRefusalsAndOldRules() {
        XCTAssertNotNil(FilingRules.ruleRefusal(FilingRule(match: .any, conditions: [RuleCondition(field: .from, words: "a@b.example"), RuleCondition(field: .body, words: "hi")], folderID: receipts.id), own: []))
        XCTAssertNil(FilingRules.ruleRefusal(FilingRule(match: .all, conditions: [RuleCondition(field: .from, words: "a@b.example"), RuleCondition(field: .body, words: "hi")], folderID: receipts.id), own: []))
        XCTAssertNotNil(FilingRules.ruleRefusal(FilingRule(match: .all, conditions: [RuleCondition(field: .to, words: "me@home.example")], folderID: receipts.id), own: ["me@home.example"]))
        XCTAssertNotNil(FilingRules.ruleRefusal(FilingRule(match: .all, conditions: [], folderID: receipts.id), own: []))
        let old = #"{"id":"1","sender":"shop@example.com","subjectContains":"invoice","folderID":"a|Receipts"}"#
        let r = try! JSONDecoder().decode(FilingRule.self, from: Data(old.utf8))
        XCTAssertEqual(r.lines.map(\.field), [.from, .subject]); XCTAssertEqual(r.effectiveMatch, .all)
        XCTAssertEqual(FilingRules.summary(of: r), "From “shop@example.com” and Subject “invoice”")
        XCTAssertTrue(FilingRules.hasRule(for: "Shop@example.com", in: [FilingRule(sender: "shop@example.com", folderID: receipts.id)]))
    }
    func testWantTextOnlyWhenTheFirstRuleNeedsIt() {
        let r = FilingRule(match: .all, conditions: [RuleCondition(field: .from, words: "@example.com"), RuleCondition(field: .body, words: "order")], folderID: receipts.id)
        let w = FilingRules.wantText(inbox: [mail("a@example.com", uid: 1), mail("a@other.example", uid: 2)], rules: [r], folders: folders, blocked: [], own: [])
        XCTAssertEqual(w.map(\.uid), [1])
        let p = FilingRules.plan(inbox: [mail("a@example.com", uid: 1)], rules: [r], folders: folders, blocked: [], own: [], texts: ["a|INBOX|1": "your order"])
        XCTAssertEqual(p.first?.mails.count, 1)
    }
}

final class SettingsSyncTests: XCTestCase {
    func testDeviceThingsStayAndWhoIsNewer() {
        var mac = AppSettings(); mac.accounts = [Demo.icloud]
        mac.listColumnWidth = 400; mac.menuBarOn = false
        var phone = AppSettings(); phone.listColumnWidth = 300
        let got = SettingsSync.applying(mac, onto: phone)
        XCTAssertEqual(got.accounts.count, 1); XCTAssertEqual(got.listColumnWidth, 300); XCTAssertTrue(got.menuBarOn)
        let t = Date()
        XCTAssertEqual(SettingsSync.step(local: phone, localStamp: nil, remote: mac, remoteStamp: t), .takeRemote)          // new iPhone
        XCTAssertEqual(SettingsSync.step(local: mac, localStamp: t, remote: nil, remoteStamp: nil), .sendLocal)             // first Mac
        XCTAssertEqual(SettingsSync.step(local: phone, localStamp: nil, remote: nil, remoteStamp: nil), .nothing)           // empty never sent
        XCTAssertEqual(SettingsSync.step(local: phone, localStamp: t.addingTimeInterval(9), remote: mac, remoteStamp: t), .takeRemote)  // no accounts here
        var newer = mac; newer.filingRules = [FilingRule(sender: "a@b.example", folderID: "a|R")]
        XCTAssertEqual(SettingsSync.step(local: newer, localStamp: t.addingTimeInterval(5), remote: mac, remoteStamp: t), .sendLocal)
        XCTAssertEqual(SettingsSync.step(local: mac, localStamp: t, remote: newer, remoteStamp: t.addingTimeInterval(5)), .takeRemote)
        var onlyWidth = mac; onlyWidth.listColumnWidth = 999
        XCTAssertEqual(SettingsSync.step(local: onlyWidth, localStamp: t, remote: mac, remoteStamp: t.addingTimeInterval(5)), .nothing)
    }
}
