import XCTest
@testable import MailCompanionCore

final class SafetyCheckTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    func testReminderWeekly() {
        var s = AppSettings()
        XCTAssertTrue(BackupCare.isDue(s, now: now))                         // never saved
        s.backupRemindedAt = now.addingTimeInterval(-3 * 86400)
        XCTAssertFalse(BackupCare.isDue(s, now: now))                        // asked 3 days ago
        s.backupRemindedAt = now.addingTimeInterval(-8 * 86400)
        XCTAssertTrue(BackupCare.isDue(s, now: now))
        s.lastBackupAt = now.addingTimeInterval(-2 * 86400)
        XCTAssertFalse(BackupCare.isDue(s, now: now))                        // fresh backup
        s.lastBackupAt = now.addingTimeInterval(-9 * 86400)
        XCTAssertTrue(BackupCare.isDue(s, now: now))
        s.backupReminder = false
        XCTAssertFalse(BackupCare.isDue(s, now: now))
    }

    func testRowsAndAge() {
        var s = AppSettings()
        s.accounts = ["a", "b"].map { MailAccount(id: $0, name: $0, address: "\($0)@example.com", kind: .icloud, colourHex: "#000000", imapHost: "imap.example.com", smtpHost: "smtp.example.com") }
        var r = SafetyCheck.rows(s, canLock: true, deviceOnly: false, device: "this Mac", signedIn: 1, now: now, calendar: utc)
        XCTAssertEqual(r.map(\.good), [false, false, false])
        XCTAssertTrue(r[1].line.contains("1 of 2 accounts needs"))
        XCTAssertTrue(r[2].line.hasPrefix("Never saved"))
        s.appLock = true; s.lastBackupAt = now.addingTimeInterval(-3 * 86400); s.lastBackupLocked = true
        r = SafetyCheck.rows(s, canLock: true, deviceOnly: true, device: "this Mac", signedIn: 2, now: now, calendar: utc)
        XCTAssertEqual(r.map(\.good), [true, true, true])
        XCTAssertEqual(r[2].line, "Saved 3 days ago, locked with your password.")
        s.lastBackupLocked = false
        XCTAssertFalse(SafetyCheck.rows(s, canLock: false, deviceOnly: false, device: "this iPhone", signedIn: 2, now: now, calendar: utc)[2].good)
        XCTAssertEqual(BackupCare.age(now.addingTimeInterval(-20 * 86400), now: now, calendar: utc), "2 weeks ago")
        // old files without the new fields: reminder on, no backup
        let old = try! JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(old.backupReminder); XCTAssertNil(old.lastBackupAt)
        // iCloud: a device that knows no backup never wipes the date of one
        var mine = AppSettings(); mine.lastBackupAt = now; mine.lastBackupLocked = true
        let merged = SettingsSync.applying(AppSettings(), onto: mine)
        XCTAssertEqual(merged.lastBackupAt, now); XCTAssertTrue(merged.lastBackupLocked)
    }
}
