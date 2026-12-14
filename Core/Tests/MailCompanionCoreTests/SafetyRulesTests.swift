import XCTest
@testable import MailCompanionCore

final class SafetyRulesTests: XCTestCase {
    func testRiskyFiles() {
        XCTAssertEqual(RiskyFileRules.check("setup.exe").risk, .danger)
        XCTAssertEqual(RiskyFileRules.check("Invoice.PDF.exe").risk, .danger)
        XCTAssertTrue(RiskyFileRules.check("invoice.pdf.exe").words.contains("dressed up"))
        XCTAssertEqual(RiskyFileRules.check("tool.command").risk, .danger)
        XCTAssertEqual(RiskyFileRules.check("photos.zip").risk, .caution)
        XCTAssertEqual(RiskyFileRules.check("budget.xlsm").risk, .caution)
        XCTAssertEqual(RiskyFileRules.check("offer.html").risk, .caution)
        XCTAssertEqual(RiskyFileRules.check("holiday.pdf").risk, .normal)
        XCTAssertEqual(RiskyFileRules.check("notes").risk, .normal)
        XCTAssertEqual(RiskyFileRules.check("exe.txt").risk, .normal)
        XCTAssertEqual(RiskyFileRules.check("photo\u{202E}gpj.exe").risk, .danger)
    }

    func testFakeSenders() {
        XCTAssertEqual(LookalikeRules.check(name: "Apple Support", address: "help@secure-mail.example")?.banner,
                       "Looks like a fake sender: the name says Apple, the address is help@secure-mail.example")
        XCTAssertNotNil(LookalikeRules.check(name: "support@paypal.com", address: "x@mailer.example"))
        XCTAssertNotNil(LookalikeRules.check(name: "Anna", address: "anna@xn--pypal-4ve.com"))
        XCTAssertNotNil(LookalikeRules.check(name: "Billing", address: "billing@paypa1.com"))
        XCTAssertNotNil(LookalikeRules.check(name: "Orders", address: "orders@arnazon.com"))
        XCTAssertNotNil(LookalikeRules.check(name: "Orders", address: "orders@amazom.com"))
        XCTAssertNotNil(LookalikeRules.check(name: "Bank", address: "login@nordea-secure.example"))
    }

    func testRealLookingGoodSendersPass() {
        XCTAssertNil(LookalikeRules.check(name: "Apple", address: "no_reply@email.apple.com"))
        XCTAssertNil(LookalikeRules.check(name: "Anna Berg via Google Drive", address: "drive-shares-noreply@google.com"))
        XCTAssertNil(LookalikeRules.check(name: "PostNord", address: "noreply@postnord.se"))
        XCTAssertNil(LookalikeRules.check(name: "Amazon.se", address: "order-update@amazon.se"))
        XCTAssertNil(LookalikeRules.check(name: "Seb Larsson", address: "seb@example.com"))      // a first name
        XCTAssertNil(LookalikeRules.check(name: "Anna Berg", address: "anna@example.com"))
        XCTAssertNil(LookalikeRules.check(name: "anna@example.com", address: "anna@example.com"))
        XCTAssertNil(LookalikeRules.check(name: "Harbour office", address: "office@harbour.example"))
        XCTAssertNil(LookalikeRules.check(name: "Maple Cafe", address: "hello@maple.example"))   // not "apple"
    }

    func testLinks() {
        let u = { URL(string: $0)! }
        XCTAssertNotNil(LinkCheckRules.warning(text: "www.mybank.example", url: u("https://evil.example/login")))
        XCTAssertNil(LinkCheckRules.warning(text: "www.mybank.example", url: u("https://login.mybank.example/x")))
        XCTAssertNil(LinkCheckRules.warning(text: "Read the offer", url: u("https://shop.example/offer")))
        XCTAssertNil(LinkCheckRules.warning(text: "invoice.pdf", url: u("https://shop.example/f/1")))
        XCTAssertNotNil(LinkCheckRules.warning(text: nil, url: u("http://192.168.4.7/login")))
        XCTAssertNotNil(LinkCheckRules.warning(text: nil, url: u("https://xn--pypal-4ve.example/")))
        XCTAssertNotNil(LinkCheckRules.warning(text: nil, url: u("https://bit.ly/3abc")))
        XCTAssertNil(LinkCheckRules.warning(text: "Mail me", url: u("mailto:anna@example.com")))
    }

    func testLinksInHTML() {
        let html = "<p><a href=\"https://evil.example/x?a=1&amp;b=2\"><b>www.mybank.example</b></a> and <a href='https://shop.example/'>Shop</a></p>"
        XCTAssertEqual(LinkCheckRules.anchors(inHTML: html).count, 2)
        XCTAssertNotNil(LinkCheckRules.warning(clicked: URL(string: "https://evil.example/x?a=1&b=2")!, html: html))
        XCTAssertNil(LinkCheckRules.warning(clicked: URL(string: "https://shop.example/")!, html: html))
    }

    func testLockTiming() {
        let now = Date(), earlier = now.addingTimeInterval(-90)
        XCTAssertTrue(LockRules.shouldLock(enabled: true, leftAt: earlier, now: now, after: 60))
        XCTAssertFalse(LockRules.shouldLock(enabled: true, leftAt: now.addingTimeInterval(-10), now: now, after: 60))
        XCTAssertFalse(LockRules.shouldLock(enabled: false, leftAt: earlier, now: now, after: 60))
        XCTAssertFalse(LockRules.shouldLock(enabled: true, leftAt: nil, now: now, after: 60))
    }

    func testFileVaultWordsNeverClaimWhenUnknown() {
        XCTAssertFalse(SecurityWords.fileVault(nil).contains("encrypted"))
        XCTAssertTrue(SecurityWords.fileVault(true).hasPrefix("Your Mac's disk is encrypted"))
        XCTAssertTrue(SecurityWords.fileVault(false).hasPrefix("FileVault is off"))
    }

    func testBackupHasNoAccountsOrPasswords() throws {
        var s = AppSettings()
        s.accounts = [MailAccount(id: "a1", name: "iCloud", address: "martin@example.com", kind: .icloud, colourHex: "#000000",
                                  imapHost: "imap.example.com", imapPort: 993, smtpHost: "smtp.example.com", smtpPort: 587, username: "martin@example.com")]
        s.blockedSenders = ["spam@example.com"]; s.favouriteFolderIDs = ["a1|INBOX"]
        s.standardAnswers = [StandardAnswer(title: "Thanks", text: "Thank you!")]
        let data = try SettingsBackup(from: s).encoded()
        let text = String(decoding: data, as: UTF8.self).lowercased()
        for bad in ["password", "martin@example.com", "imap.example.com", "\"accounts\"", "username"] { XCTAssertFalse(text.contains(bad), bad) }
        var back = SettingsBackup.decode(data)
        XCTAssertEqual(back?.blockedSenders, ["spam@example.com"])
        XCTAssertEqual(back?.version, 1)
        // Applying it leaves the accounts alone.
        var target = s; target.blockedSenders = []; back?.apply(to: &target)
        XCTAssertEqual(target.blockedSenders, ["spam@example.com"]); XCTAssertEqual(target.accounts.count, 1)
        XCTAssertNil(SettingsBackup.decode(Data("{\"hello\":1}".utf8)))
        back = SettingsBackup.decode(Data("{\"version\":9,\"blockedSenders\":[\"a@b.example\"],\"future\":true}".utf8))
        XCTAssertEqual(back?.blockedSenders, ["a@b.example"])
    }

    func testLockedBackupRoundTrip() throws {
        var s = AppSettings(); s.blockedSenders = ["spam@example.com"]
        s.standardAnswers = [StandardAnswer(title: "Thanks", text: "Thank you, Anna Berg")]
        let locked = try SettingsBackup(from: s).protected(password: "harbour-office")
        XCTAssertTrue(SettingsBackup.isProtected(locked))
        XCTAssertFalse(String(decoding: locked, as: UTF8.self).contains("spam@example.com"))
        XCTAssertNil(SettingsBackup.decode(locked))                     // not readable as a plain file
        let plain = try XCTUnwrap(SettingsBackup.open(locked, password: "harbour-office"))
        XCTAssertEqual(SettingsBackup.decode(plain)?.blockedSenders, ["spam@example.com"])
        XCTAssertFalse(SettingsBackup.isProtected(try SettingsBackup(from: s).encoded()))  // plain files stay as before
        XCTAssertEqual(SettingsBackup.passwordProblem("short", again: "short"), "The password needs at least 8 characters.")
        XCTAssertEqual(SettingsBackup.passwordProblem("long enough", again: "long enougH"), "The two passwords are not the same.")
        XCTAssertNil(SettingsBackup.passwordProblem("long enough", again: "long enough"))
    }

    func testLockedBackupWrongPasswordFailsPlainly() throws {
        let locked = try SettingsBackup().protected(password: "harbour-office")
        XCTAssertNil(SettingsBackup.open(locked, password: "harbour-offices"))
        XCTAssertNil(SettingsBackup.open(locked, password: ""))
        XCTAssertNil(SettingsBackup.open(Data(locked.prefix(30)), password: "harbour-office"))   // cut short
        XCTAssertNil(SettingsBackup.open(Data("{\"keys\":{}}".utf8), password: "harbour-office"))  // a plain file
    }

    func testClickedLinkIsMatchedAfterWebKitTidiesIt() {
        let html = "<a href=\"http://Evil.com\">www.bank.com</a>"
        XCTAssertNotNil(LinkCheckRules.warning(clicked: URL(string: "http://evil.com/")!, html: html))
    }

    func testRestoreKeepsWhatTheFileDoesNotHold() {
        var s = AppSettings(); s.blockedSenders = ["a@x.com"]; s.standardAnswers = [StandardAnswer(title: "t", text: "x")]
        let file = Data("{\"version\":1,\"blockedSenders\":[\"b@y.com\"]}".utf8)
        guard let b = SettingsBackup.decode(file) else { return XCTFail() }
        b.apply(to: &s)
        XCTAssertEqual(s.blockedSenders, ["b@y.com"]); XCTAssertEqual(s.standardAnswers.count, 1)
        XCTAssertTrue(b.question(now: s).contains("stay as they are: Filing rules, Standard answers"))
    }
    func testOldOfficeFilesGetACaution() {
        XCTAssertEqual(RiskyFileRules.check("Invoice.doc").risk, .caution)
        XCTAssertEqual(RiskyFileRules.check("Budget.XLS").risk, .caution)
        XCTAssertEqual(RiskyFileRules.check("Report.docx").risk, .normal)
    }
    func testUnsubscribeNotesAnotherSite() {
        XCTAssertEqual(UnsubscribeRules.otherSiteNote(site: "news.shop.example", senderAddress: "hello@shop.example"), "")
        XCTAssertTrue(UnsubscribeRules.otherSiteNote(site: "list.mailer.example", senderAddress: "hello@shop.example").contains("not shop.example"))
    }
}
