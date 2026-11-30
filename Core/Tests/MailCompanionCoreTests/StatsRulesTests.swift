import XCTest
@testable import MailCompanionCore

final class StatsRulesTests: XCTestCase {
    func testCountsFromDemoLikeMail() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let a = Demo.icloud
        let folders = Demo.folders(a)
        func mail(_ uid: UInt32, _ id: String, from: Person, hoursAgo: Double, folder: String = "INBOX", read: Bool = true, reply: String? = nil) -> MailMessage {
            MailMessage(accountID: a.id, folderPath: folder, uid: uid, messageID: id, inReplyTo: reply, subject: "s", from: from, date: now.addingTimeInterval(-hoursAgo * 3600), isRead: read)
        }
        let ms = [
            mail(1, "<1>", from: Demo.anna, hoursAgo: 10, read: false),
            mail(2, "<2>", from: Demo.anna, hoursAgo: 30, folder: "Archive"),
            mail(3, "<3>", from: Demo.jonas, hoursAgo: 50, folder: "Deleted Messages"),
            mail(4, "<4>", from: Demo.jonas, hoursAgo: 52),
            mail(5, "<4>", from: Demo.jonas, hoursAgo: 52, folder: "Archive"),                 // same Message-ID, counted once
            mail(6, "<r1>", from: Demo.me, hoursAgo: 8, folder: "Sent Messages", reply: "<1>"), // 2 h after <1>
            mail(7, "<r2>", from: Demo.me, hoursAgo: 28, folder: "Sent Messages", reply: "<2>"), // 2 h
            mail(8, "<r3>", from: Demo.me, hoursAgo: 40, folder: "Sent Messages", reply: "<3>"), // 10 h
        ]
        let s = StatsRules.compute(messages: ms, folders: folders, myAddresses: ["ME@example.com"], now: now, calendar: cal)
        XCTAssertEqual(s.waitingTotal, 1)
        XCTAssertEqual(s.receivedTotal, 4); XCTAssertEqual(s.sentTotal, 3)
        XCTAssertEqual(s.days.count, 28)
        XCTAssertEqual(s.topSenders.first?.count, 2)
        XCTAssertEqual(s.whereItWent.inbox, 2); XCTAssertEqual(s.whereItWent.filed, 1); XCTAssertEqual(s.whereItWent.trash, 1)
        XCTAssertEqual(s.whereItWent.inboxPercent + s.whereItWent.filedPercent + s.whereItWent.trashPercent + s.whereItWent.junkPercent, 100)
        XCTAssertEqual(s.answerTime?.count, 3); XCTAssertEqual(s.answerTime?.words, "2 hours")
        XCTAssertEqual(StatsRules.percents([1, 1, 1, 0]).reduce(0, +), 100)
        XCTAssertEqual(StatsRules.durationWords(2 * 86400), "2 days")
    }
}
