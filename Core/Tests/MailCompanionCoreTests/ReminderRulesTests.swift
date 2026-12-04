import XCTest
@testable import MailCompanionCore

final class ReminderRulesTests: XCTestCase {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Stockholm")!; return c }
    func date(_ s: String) -> Date { let f = ISO8601DateFormatter(); f.timeZone = cal.timeZone; f.formatOptions = [.withInternetDateTime]; return f.date(from: s)! }
    func mail(_ from: String, _ d: Date, thread: String = "t1") -> MailMessage {
        MailMessage(accountID: "a", folderPath: "INBOX", uid: UInt32(d.timeIntervalSince1970 / 100), messageID: UUID().uuidString, threadID: thread,
                    subject: "Pottery", from: Person(name: "", address: from), date: d)
    }

    func testSnoozeChoicesOnAWeekdayMorning() {
        let now = date("2026-12-02T09:00:00+01:00")      // Wednesday
        let c = WhenRules.snoozeChoices(now: now, calendar: cal)
        XCTAssertEqual(c.map(\.title), ["In 3 hours", "This evening", "Tomorrow morning", "This weekend", "Next week"])
        XCTAssertEqual(c.first { $0.title == "This weekend" }?.date, date("2026-12-05T09:00:00+01:00"))
        XCTAssertEqual(c.first { $0.title == "Next week" }?.date, date("2026-12-07T08:00:00+01:00"))
    }
    func testNoEveningLateAndNoWeekendOnSaturday() {
        let c = WhenRules.snoozeChoices(now: date("2026-12-05T19:00:00+01:00"), calendar: cal)   // Saturday evening
        XCTAssertFalse(c.map(\.title).contains("This evening")); XCTAssertFalse(c.map(\.title).contains("This weekend"))
    }
    func testHidingAndDue() {
        let now = date("2026-12-02T09:00:00+01:00")
        let list = [Conversation(id: "t1", messages: [mail("a@x.com", now)]), Conversation(id: "t2", messages: [mail("b@x.com", now, thread: "t2")])]
        let s = [SnoozeEntry(threadKey: "t1", until: now.addingTimeInterval(60))]
        XCTAssertEqual(SnoozeRules.hiding(list, snoozed: s, now: now).map(\.id), ["t2"])
        XCTAssertEqual(SnoozeRules.hiding(list, snoozed: s, now: now.addingTimeInterval(61)).count, 2)
        XCTAssertEqual(SnoozeRules.due(s, now: now.addingTimeInterval(61)).back.count, 1)
    }
    func testReminderAnsweredOnlyByAnotherPerson() {
        let sent = date("2026-12-01T10:00:00+01:00")
        let r = ReplyReminder(threadKey: "t1", due: date("2026-12-04T08:00:00+01:00"), sentDate: sent, subject: "Pottery")
        let mineOnly = Conversation(id: "t1", messages: [mail("me@icloud.com", sent), mail("me@icloud.com", sent.addingTimeInterval(500))])
        XCTAssertFalse(ReminderRules.answered(r, in: mineOnly, own: ["me@icloud.com"]))
        let answered = Conversation(id: "t1", messages: [mail("me@icloud.com", sent), mail("anna@example.com", sent.addingTimeInterval(900))])
        XCTAssertTrue(ReminderRules.answered(r, in: answered, own: ["ME@icloud.com"]))
        XCTAssertEqual(ReminderRules.state(r, in: mineOnly, own: ["me@icloud.com"], now: date("2026-12-04T09:00:00+01:00")), .overdue)
        XCTAssertEqual(ReminderRules.state(r, in: mineOnly, own: ["me@icloud.com"], now: date("2026-12-02T09:00:00+01:00")), .waiting)
    }
}
