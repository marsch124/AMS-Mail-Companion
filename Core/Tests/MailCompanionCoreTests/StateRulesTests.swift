import XCTest
@testable import MailCompanionCore

/// 0.21 lane "state": did it work, and does the user know.
final class StateRulesTests: XCTestCase {
    func mail(_ id: String, uid: UInt32, folder: String = "Deleted Messages", from: String = "anna@example.com", date: Date = Date(timeIntervalSince1970: 1000)) -> MailMessage {
        MailMessage(accountID: "a", folderPath: folder, uid: uid, messageID: id, threadID: "t1", subject: "Pottery", from: Person(name: "", address: from), date: date)
    }

    func testUndoPicksTheServerNumbersByMessageID() {
        let wanted = [mail("<1@x>", uid: 5, folder: "INBOX"), mail("<2@x>", uid: 6, folder: "INBOX")]
        let inTrash = [mail("<1@x>", uid: Syncer.standInBase + 1), mail("<1@x>", uid: 812), mail("<3@x>", uid: 813)]
        let r = UndoRules.serverCopies(of: wanted, in: inTrash)
        XCTAssertEqual(r.found.map(\.uid), [812])            // never the stand-in number
        XCTAssertEqual(r.missing, ["<2@x>"])
    }

    func testPendingFlagWishIsLaidOverACheckAndTheNewerWishWins() {
        let m = mail("<1@x>", uid: 5, folder: "INBOX")
        var list = PendingFlagRules.adding(PendingFlagChange(accountID: "a", messages: [m], flag: .read, value: true), to: [])
        list = PendingFlagRules.adding(PendingFlagChange(accountID: "a", messages: [m], flag: .read, value: false), to: list)
        XCTAssertEqual(list.count, 1)
        var fromServer = m; fromServer.isRead = true            // a check brought the old state back
        XCTAssertEqual(PendingFlagRules.overlay(list, on: [fromServer]).first?.isRead, false)
        XCTAssertTrue(PendingFlagRules.overlay(list, on: [m]).isEmpty)   // already as wished: nothing to save
    }

    func testSnoozedConversationWakesWhenSomeoneElseWrites() {
        let set = Date(timeIntervalSince1970: 2000)
        let e = SnoozeEntry(threadKey: "t1", until: set.addingTimeInterval(86400), setAt: set)
        let quiet = Conversation(id: "t1", messages: [mail("<1@x>", uid: 1, date: set.addingTimeInterval(-60))])
        let mineLater = Conversation(id: "t1", messages: quiet.messages + [mail("<2@x>", uid: 2, from: "me@example.com", date: set.addingTimeInterval(60))])
        let replied = Conversation(id: "t1", messages: quiet.messages + [mail("<3@x>", uid: 3, date: set.addingTimeInterval(60))])
        XCTAssertTrue(SnoozeRules.hiding([quiet], snoozed: [e], now: set, own: ["me@example.com"]).isEmpty)
        XCTAssertTrue(SnoozeRules.hiding([mineLater], snoozed: [e], now: set, own: ["me@example.com"]).isEmpty)
        XCTAssertEqual(SnoozeRules.hiding([replied], snoozed: [e], now: set, own: ["me@example.com"]).count, 1)
        // A file of 0.20 has no setAt: it still loads, and only the time wakes it.
        let old = try! JSONDecoder().decode(SnoozeEntry.self, from: Data(#"{"threadKey":"t1","until":100000}"#.utf8))
        XCTAssertNil(old.setAt)
    }

    func testErrorsBecomePlainSentences() {
        XCTAssertEqual(PlainErrors.sentence(URLError(.notConnectedToInternet), service: "Gmail"), "This device is not connected to the internet. Try again when it is.")
        XCTAssertFalse(PlainErrors.sentence(NSError(domain: "NSURLErrorDomain", code: -1009)).contains("-1009"))
        XCTAssertEqual(PlainErrors.sentence(CocoaError(.fileWriteNoPermission)), "This app may not save there. Choose another place.")
        XCTAssertEqual(SyncWords.status(problems: ["iCloud did not accept the password."], stillLoading: [], tries: 1, filed: nil, time: "14:02", checkKey: "C"),
                       "iCloud did not accept the password.")
    }
}
