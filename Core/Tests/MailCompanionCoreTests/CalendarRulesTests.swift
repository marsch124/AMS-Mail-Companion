import XCTest
@testable import MailCompanionCore

final class CalendarRulesTests: XCTestCase {
    /// An invented class mail: "1pm ET" read as 19:00 in Sweden, the Zoom link taken out of a counting link.
    func testMailBecomesEventWithTimeZoneAndJoinLink() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let sent = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 15))!
        let hidden = Data("https://us02web.zoom.us/j/123456789".utf8).base64EncodedString()
        let p = CalendarRules.proposal(subject: "Re: Pottery class starts at 1pm ET 🎨", sender: "Sample Studio", sent: sent,
                                       text: "See you today at 1pm ET.", html: "<a href=\"https://track.example.com/c/\(hidden)\">Join</a>",
                                       now: sent, calendar: cal)
        XCTAssertTrue(p.timeFound)
        XCTAssertEqual(cal.component(.hour, from: p.draft.start), 19)
        XCTAssertEqual(p.draft.end.timeIntervalSince(p.draft.start), 3600)
        XCTAssertEqual(p.join?.service, "Zoom")
        XCTAssertEqual(p.draft.place, "https://us02web.zoom.us/j/123456789")
        XCTAssertEqual(p.draft.title, "Pottery class")
        XCTAssertNil(p.draft.problem)
    }

    /// The PARAGON task from Add to calendar: "Prepare: <name> >day before", with the link back to the mail.
    func testPrepareTaskDueTheDayBefore() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let start = cal.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 19))!
        let m = Demo.messages()[0].0
        let due = ParagonLink.prepareDay(eventStart: start, dayBefore: true, calendar: cal)
        let url = ParagonLink.prepareLink(for: m, event: "Pottery class", due: due, calendar: cal)
        let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value ?? ""
        XCTAssertTrue(text.hasPrefix("Prepare: Pottery class >2026-12-02 [Open the mail]("))
        XCTAssertTrue(text.contains("amsmailcompanion://m?id="))
    }
}
