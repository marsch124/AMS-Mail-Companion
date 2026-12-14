import XCTest
@testable import MailCompanionCore

final class MenuBarRulesTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return c
    }()
    private func at(_ d: Int, _ h: Int, _ m: Int, month: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: month, day: d, hour: h, minute: m))!
    }
    private func mail(_ id: String, _ from: String, _ name: String, _ date: Date, read: Bool = false, uid: UInt32 = 1) -> MailMessage {
        MailMessage(accountID: "a", folderPath: "INBOX", uid: uid, messageID: id, subject: "Hello",
                    from: Person(name: name, address: from), date: date, isRead: read)
    }

    func testNewestDedupesAndClamps() {
        var list = (0..<30).map { mail("m\($0)", "x\($0)@example.com", "", at(1, 8, 0).addingTimeInterval(Double($0) * 60), uid: UInt32($0)) }
        list.append(mail("m29", "x29@example.com", "", at(1, 8, 0), uid: 99)) // same mail in another folder
        let r = MenuBarRules.newest(list, limit: 8)
        XCTAssertEqual(r.count, 8)
        XCTAssertEqual(r.first?.messageID, "m29")
        XCTAssertEqual(r.filter { $0.messageID == "m29" }.count, 1)
        XCTAssertEqual(MenuBarRules.newest(list, limit: 1).count, 5)
        XCTAssertEqual(MenuBarRules.newest(list, limit: 500).count, 30)
    }

    func testGroupsOrder() {
        let l = [mail("1", "Anna@Example.com", "Anna Berg", at(1, 9, 0)),
                 mail("2", "bo@example.com", "Bo", at(1, 10, 0), read: true),
                 mail("3", "anna@example.com", "Anna Berg", at(1, 11, 0))]
        let g = MenuBarRules.groups(l)
        XCTAssertEqual(g.map(\.id), ["anna@example.com", "bo@example.com"])
        XCTAssertEqual(g[0].messages.map(\.messageID), ["3", "1"])
        XCTAssertEqual(g[0].unread, 2)
        XCTAssertEqual(g[1].unread, 0)
        XCTAssertEqual(g[0].newest, at(1, 11, 0))
        XCTAssertEqual(MenuBarRules.groups([mail("4", "", "Harbour office", at(1, 9, 0))]).first?.id, "Harbour office")
    }

    func testIcon() {
        XCTAssertEqual(MenuBarRules.icon(unread: 0, problem: nil), .quiet)
        XCTAssertEqual(MenuBarRules.icon(unread: 3, problem: nil), .new(3))
        XCTAssertEqual(MenuBarRules.icon(unread: 3, problem: ""), .new(3))
        XCTAssertEqual(MenuBarRules.icon(unread: 3, problem: "Cannot connect"), .problem)
    }

    func testMarkText() {
        XCTAssertEqual(MenuBarRules.markText(unread: 3, mark: .number), "3")
        XCTAssertEqual(MenuBarRules.markText(unread: 99, mark: .number), "99")
        XCTAssertEqual(MenuBarRules.markText(unread: 100, mark: .number), "99+")
        XCTAssertNil(MenuBarRules.markText(unread: 0, mark: .number))
        XCTAssertNil(MenuBarRules.markText(unread: 5, mark: .dot))
        XCTAssertNil(MenuBarRules.markText(unread: 5, mark: .plain))
    }

    func testWhen() {
        let now = at(5, 12, 0)
        XCTAssertEqual(MenuBarRules.when(at(5, 8, 47), now: now, calendar: cal), "08:47")
        XCTAssertEqual(MenuBarRules.when(at(4, 18, 34), now: now, calendar: cal), "yesterday 18:34")
        XCTAssertEqual(MenuBarRules.when(at(3, 9, 5), now: now, calendar: cal), "3 Dec 09:05")
    }

    func testHover() {
        let now = at(5, 12, 0)
        let c = at(5, 11, 58)
        func h(_ u: Int, _ n: Date?, _ ch: Date?, _ p: String?) -> String {
            MenuBarRules.hover(unread: u, newestUnread: n, checked: ch, problem: p, now: now, calendar: cal)
        }
        XCTAssertEqual(h(0, nil, c, nil), "Everything is read\nChecked 11:58")
        XCTAssertEqual(h(1, at(5, 8, 47), c, nil), "1 mail not read, newest at 08:47\nChecked 11:58")
        XCTAssertEqual(h(3, at(4, 18, 34), c, nil), "3 mails not read, newest at yesterday 18:34\nChecked 11:58")
        XCTAssertEqual(h(3, at(5, 8, 47), c, "Cannot reach the server"), "Cannot reach the server\nLast checked: 11:58")
        XCTAssertEqual(h(0, nil, nil, nil), "Everything is read\nNot checked yet")
    }

    func testMenuOrder() {
        typealias E = MenuBarRules.IconMenuEntry
        XCTAssertEqual(E.allCases, [.checkNow, .openApp, .goThrough, .settings, .separator, .quit])
        XCTAssertEqual(E.allCases.map(\.title), ["Check for mail now", "Open AMS Mail Companion",
            "Go through the Inbox", "Settings…", "", "Quit AMS Mail Companion"])
    }
}
