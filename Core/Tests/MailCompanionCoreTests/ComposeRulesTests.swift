import XCTest
@testable import MailCompanionCore

final class ComposeRulesTests: XCTestCase {
    let mine = ["me@example.com", "me@example.org"]
    func original() -> (MailMessage, MailBody) {
        var m = Demo.messages().map(\.0).first { $0.messageID == "<b4@example.com>" }!
        m.to = [Demo.me, Demo.jonas]; m.cc = [Person(name: "Book club", address: "club@books.example"), Demo.anna]
        return (m, MailBody(text: "Lovely.\nCan you book?\n\n> Good."))
    }

    func testReplyGoesToSenderWithQuote() {
        let (m, b) = original()
        let r = ComposeRules.reply(to: m, body: b, all: false, myAddresses: mine, now: Date())
        XCTAssertEqual(r.to.map(\.address), ["anna@example.com"]); XCTAssertTrue(r.cc.isEmpty)
        XCTAssertEqual(r.subject, "Re: Boat trip in June")
        XCTAssertEqual(r.inReplyTo, "<b4@example.com>"); XCTAssertEqual(r.references.last, "<b4@example.com>")
        XCTAssertTrue(r.text.hasPrefix("\nOn \(ComposeRules.dateText(m.date)), Anna Berg wrote:\n> Lovely.\n> Can you book?\n>\n> > Good."))
    }
    func testReplyAllKeepsOthersOnceWithoutMe() {
        let (m, b) = original()
        let r = ComposeRules.reply(to: m, body: b, all: true, myAddresses: mine, now: Date())
        XCTAssertEqual(r.to.map(\.address), ["anna@example.com", "jonas@example.com"])
        XCTAssertEqual(r.cc.map(\.address), ["club@books.example"])
    }
    func testSubjectGetsPrefixOnce() {
        var (m, b) = original(); m.subject = "Re: Plans"
        XCTAssertEqual(ComposeRules.reply(to: m, body: b, all: false, myAddresses: mine, now: Date()).subject, "Re: Plans")
        m.subject = "Fwd: Plans"
        XCTAssertEqual(ComposeRules.forward(m, body: b, now: Date()).subject, "Fwd: Plans")
        m.subject = "Plans"
        XCTAssertEqual(ComposeRules.forward(m, body: b, now: Date()).subject, "Fwd: Plans")
    }
    func testForwardBlock() {
        let (m, b) = original()
        let f = ComposeRules.forward(m, body: b, now: Date())
        XCTAssertTrue(f.text.contains("---------- Forwarded message ----------\nFrom: Anna Berg <anna@example.com>\nDate: "))
        XCTAssertTrue(f.text.contains("Subject: Re: Boat trip in June"))
        XCTAssertTrue(f.to.isEmpty)
    }
    func testProblems() {
        var mail = OutgoingMail(accountID: "a")
        XCTAssertEqual(ComposeRules.problems(mail).blocking, ["Add someone to send to"])
        mail.to = [Person(address: "anna@example")]
        XCTAssertEqual(ComposeRules.problems(mail).blocking, ["anna@example does not look like a mail address"])
        mail.to = [Demo.anna]
        XCTAssertEqual(ComposeRules.problems(mail), MailProblems(blocking: [], warnings: ["No subject — send anyway?"]))
        mail.subject = "Hi"; XCTAssertTrue(ComposeRules.problems(mail).isEmpty)
    }
    func testAttachmentWarningIgnoresQuotedLines() {
        var mail = OutgoingMail(accountID: "a", to: [Demo.anna], subject: "Hi", text: "Thanks.\n> see the attached file")
        XCTAssertTrue(ComposeRules.problems(mail).warnings.isEmpty)
        mail.text = "Thanks, bifogar filen.\n> old"
        XCTAssertEqual(ComposeRules.problems(mail).warnings, ["You mention an attachment but none is added"])
        mail.attachmentPaths = ["/tmp/x.pdf"]
        XCTAssertTrue(ComposeRules.problems(mail).warnings.isEmpty)
    }
    func testParsePeople() {
        let p = ComposeRules.parsePeople("Anna Berg <anna@example.com>, jonas@example.com; \"Lind, Jonas\" <j@example.org>")
        XCTAssertEqual(p, [Person(name: "Anna Berg", address: "anna@example.com"), Person(address: "jonas@example.com"), Person(name: "Lind, Jonas", address: "j@example.org")])
    }
    func testFromAccount() {
        let (m, _) = original()
        XCTAssertEqual(ComposeRules.fromAccount(for: m, accounts: [Demo.gmail, Demo.icloud]), Demo.icloud.id)
        XCTAssertEqual(ComposeRules.fromAccount(for: nil, accounts: [Demo.gmail, Demo.icloud]), Demo.gmail.id)
    }

    func testStandardAnswerGoesAboveTheQuoteAndFromLineShowsName() {
        let (m, b) = original()
        let r = ComposeRules.reply(to: m, body: b, all: false, myAddresses: mine)
        let t = ComposeRules.insertAnswer("Thank you — received", into: r.text)
        XCTAssertTrue(t.hasPrefix("Thank you — received\n\nOn "))
        XCTAssertTrue(t.hasSuffix("> > Good."))
        XCTAssertEqual(ComposeRules.insertAnswer("Hi", into: "Hello\n\nOn 1 Jan 2027 at 09:00, Anna wrote:\n> x"), "Hello\n\nHi\n\nOn 1 Jan 2027 at 09:00, Anna wrote:\n> x")
        XCTAssertEqual(ComposeRules.insertAnswer("Hi", into: ""), "Hi")
        XCTAssertEqual(ComposeRules.insertAnswer("X", into: "abcd", atOffset: 2), "abXcd")
        var a = MailAccount.icloud(address: "anna@example.com")
        XCTAssertEqual(ComposeRules.fromLine(a), "anna@example.com")
        a.personName = "Anna Berg"
        XCTAssertEqual(ComposeRules.fromLine(a), "Anna Berg <anna@example.com>")
    }

    func testCheckNamesWarnsAboutAWrongGreetingAndACrowd() {
        var mail = OutgoingMail(accountID: "a", to: [Person(name: "Anna Berg", address: "anna@example.com")], subject: "Hello", text: "Hi Jonas,\nsee you soon")
        XCTAssertEqual(ComposeRules.problems(mail).warnings, ["The mail says “Jonas”, but nobody you write to is called Jonas"])
        mail.text = "Hi Anna,\nsee you"; XCTAssertTrue(ComposeRules.problems(mail).warnings.isEmpty)
        mail.text = "Hi all,\nsee you"; XCTAssertTrue(ComposeRules.problems(mail).warnings.isEmpty)
        mail.to = (1...8).map { Person(name: "P\($0)", address: "p\($0)@example.com") }; mail.text = "Hello"
        XCTAssertEqual(ComposeRules.problems(mail).warnings, ["This goes to 8 people — is that right?"])
    }
}
