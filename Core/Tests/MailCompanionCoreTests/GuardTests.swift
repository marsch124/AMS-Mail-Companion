import XCTest
@testable import MailCompanionCore

/// 0.21 lane guard: settings that travel, what is asked first, safety copies, what a removed mail copy takes along.
final class GuardTests: XCTestCase {
    /// A filing rule made on the iPhone survives a newer click on the Mac; a click alone does not count as a change.
    func testListsJoinItemByItemAndClicksStayHome() {
        var base = AppSettings(); base.accounts = [Demo.icloud]; base.blockedSenders = ["old@example.com"]
        var phone = base; phone.filingRules = [FilingRule(sender: "news@example.com", folderID: "a|News")]
        var mac = base; mac.noteUse(of: "a|Inbox"); mac.unreadOnly = true
        XCTAssertFalse(SettingsSync.differ(mac, base))                                 // a click alone stays on the Mac
        mac.blockedSenders = []                                                        // the Mac removed a blocked sender
        let joined = SettingsSync.merge(winner: mac, other: phone, base: base)
        XCTAssertEqual(joined.filingRules.count, 1)                                    // the iPhone's rule is kept
        XCTAssertEqual(joined.blockedSenders, [])                                      // the Mac's removal is kept
        XCTAssertEqual(SettingsSync.merge(winner: mac, other: phone, base: nil).blockedSenders, ["old@example.com"])  // no base: nothing removed
    }

    /// A remote change may not turn the lock off, add an account or move a server without a question; hosts follow the kind.
    func testRemoteChangesAskedFirstAndHostsFixed() {
        var local = AppSettings(); local.appLock = true; local.accounts = [Demo.icloud]
        var remote = local; remote.appLock = false
        remote.accounts[0].imapHost = "imap.bad.example"; remote.accounts[0].colourHex = "#6B5BD6"
        remote.accounts.append(.gmail(address: "anna@example.com"))
        XCTAssertEqual(SettingsSync.questions(from: local, to: remote).count, 3)
        let safe = SettingsSync.withoutAsked(remote, local: local)
        XCTAssertTrue(safe.appLock); XCTAssertEqual(safe.accounts.count, 1)
        XCTAssertEqual(safe.accounts[0].imapHost, Demo.icloud.imapHost); XCTAssertEqual(safe.accounts[0].colourHex, "#6B5BD6")
        XCTAssertEqual(SettingsSync.fixedHosts(remote).accounts[0].imapHost, "imap.mail.me.com")
        var r = AppSettings(); r.reminders = [ReplyReminder(threadKey: "t1", due: Date(), sentDate: Date(), subject: "Dinner on Friday")]
        XCTAssertEqual(SettingsSync.travelling(r).reminders[0].subject, "")             // no subject goes to iCloud
        XCTAssertEqual(SettingsSync.keepingSubjects(SettingsSync.travelling(r), from: r).reminders[0].subject, "Dinner on Friday")
    }

    func testSafetyCopiesAtMostHourlyAndOnePerDayKept() {
        let now = Date(timeIntervalSince1970: 1_800_000_000 + 4 * 3600)   // noon UTC, so the 10 hourly copies stay on one day anywhere the test runs
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertFalse(SafetyCopyRules.shouldWrite(newest: now.addingTimeInterval(-600), now: now))
        XCTAssertTrue(SafetyCopyRules.shouldWrite(newest: now.addingTimeInterval(-3700), now: now))
        let hourly = (0..<10).map { now.addingTimeInterval(Double(-$0) * 3600) }
        let days = (1...9).map { now.addingTimeInterval(Double(-$0) * 86400 - 60) }
        let kept = SafetyCopyRules.keep(hourly + days, now: now, calendar: utc)
        XCTAssertTrue(kept.isSuperset(of: hourly.prefix(6)))
        XCTAssertTrue(kept.contains(days[0])); XCTAssertFalse(kept.contains(days[8]))
    }

    func testRemovedMailCopyTakesItsFilesAndAccountThingsOnly() {
        XCTAssertEqual(LocalCopyRules.mailFiles(in: ["mail.sqlite", "mail.sqlite-wal", "drafts.json", "scheduled.json", "settings.json", "Safety copies"]),
                       ["drafts.json", "scheduled.json"])
        var s = AppSettings(); s.favouriteFolderIDs = ["a|Inbox", "b|Inbox"]; s.recentFolderIDs = ["a|News"]
        s.snoozed = [SnoozeEntry(threadKey: "t1", until: Date()), SnoozeEntry(threadKey: "t2", until: Date())]
        s.filingRules = [FilingRule(sender: "news@example.com", folderID: "a|News")]
        let t = LocalCopyRules.settings(s, without: "a", threadKeys: ["t1"])
        XCTAssertEqual(t.favouriteFolderIDs, ["b|Inbox"]); XCTAssertTrue(t.recentFolderIDs.isEmpty)
        XCTAssertEqual(t.snoozed.map(\.threadKey), ["t2"]); XCTAssertEqual(t.filingRules.count, 1)
    }
}
