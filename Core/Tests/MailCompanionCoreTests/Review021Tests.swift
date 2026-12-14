import XCTest
@testable import MailCompanionCore

/// 0.21 review fixes: one small data test per new rule. Invented mail only.
final class Review021Tests: XCTestCase {
    func mail(_ id: String, uid: UInt32, folder: String = "Archive", from: String = "anna@example.com", date: Date = Date(timeIntervalSince1970: 1000)) -> MailMessage {
        MailMessage(accountID: "a", folderPath: folder, uid: uid, messageID: id, threadID: "t1", subject: "Pottery class", from: Person(name: "Anna Berg", address: from), date: date)
    }

    // M1: a wish on a stand-in number waits, then goes to the server's own copies by Message-ID.
    func testStandInWishWaitsThenFindsTheServerCopies() {
        let standIn = mail("<1@x>", uid: Syncer.standInBase + 3)
        let change = PendingFlagChange(accountID: "a", messages: [standIn], flag: .starred, value: true)
        XCTAssertEqual(PendingFlagRules.resolved(change, in: [standIn]).targets.map(\.uid), [Syncer.standInBase + 3])   // before the check
        let after = PendingFlagRules.resolved(change, in: [mail("<1@x>", uid: 77), mail("<1@x>", uid: 78), mail("<2@x>", uid: 79)])
        XCTAssertEqual(after.targets.map(\.uid).sorted(), [77, 78])
        XCTAssertTrue(PendingFlagRules.resolved(change, in: []).targets.isEmpty)                                       // gone from there
    }

    // M5: the file keeps only folder, number and Message-ID — and a file of before still loads.
    func testPendingChangeKeepsNoMailText() throws {
        let data = try JSONEncoder().encode(PendingFlagChange(accountID: "a", messages: [mail("<1@x>", uid: 5)], flag: .read, value: true))
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(text.contains("Pottery") || text.contains("anna@example.com"))
        let old = #"{"accountID":"a","flag":"read","value":true,"messages":[{"accountID":"a","folderPath":"INBOX","uid":5,"messageID":"<1@x>","subject":"Pottery"}]}"#
        XCTAssertEqual(try JSONDecoder().decode(PendingFlagChange.self, from: Data(old.utf8)).targets.first?.uid, 5)
        XCTAssertTrue(LocalCopyRules.mailFiles(in: ["pending-changes.json", "settings.json"]) == ["pending-changes.json"])
    }

    // M7: every copy moved comes back; a mail without a Message-ID keeps the same stand-in in any folder and at every launch.
    func testUndoCountsCopiesAndNoIDMailsStayFindable() {
        let wanted = [mail("<1@x>", uid: 5, folder: "INBOX"), mail("<1@x>", uid: 6, folder: "INBOX")]
        let r = UndoRules.serverCopies(of: wanted, in: [mail("<1@x>", uid: 812), mail("<1@x>", uid: 813), mail("<1@x>", uid: 700)])
        XCTAssertEqual(r.found.map(\.uid), [812, 813]); XCTAssertTrue(r.missing.isEmpty)
        let one = UndoRules.serverCopies(of: wanted, in: [mail("<1@x>", uid: 812)])
        XCTAssertEqual(one.missing, ["<1@x>"])
        let d = Date(timeIntervalSince1970: 5000)
        let a = MissingMessageID.standIn(from: "Shop@example.com", date: d, subject: "Order", size: 1200, accountID: "acc12345")
        XCTAssertEqual(a, MissingMessageID.standIn(from: "shop@example.com", date: d, subject: "Order", size: 1200, accountID: "acc12345"))
        XCTAssertNotEqual(a, MissingMessageID.standIn(from: "shop@example.com", date: d, subject: "Order 2", size: 1200, accountID: "acc12345"))
        XCTAssertEqual(StableHash.hex("abc"), "e71fa2190541574b")   // FNV-1a 64: fixed for ever
    }

    // M3: a snooze on a conversation that still has mail of the other account stays.
    func testRemovingOneAccountKeepsSharedConversationSnooze() {
        var s = AppSettings()
        s.snoozed = [SnoozeEntry(threadKey: "shared", until: Date()), SnoozeEntry(threadKey: "only-a", until: Date())]
        let t = LocalCopyRules.settings(s, without: "a", threadKeys: ["shared", "only-a"], stillUsed: ["shared"])
        XCTAssertEqual(t.snoozed.map(\.threadKey), ["shared"])
    }

    // L1: the first meeting after the update does not bring back what the newer device removed.
    func testFirstMeetingDoesNotBringBackRemovals() {
        var older = AppSettings(); older.blockedSenders = ["spam@example.com", "ads@example.com"]
        var newer = AppSettings(); newer.blockedSenders = ["ads@example.com", "new@example.com"]
        let base = SettingsSync.firstBase(localIsNewer: false, local: older, remote: newer)
        XCTAssertEqual(Set(SettingsSync.merge(winner: newer, other: older, base: base).blockedSenders), ["ads@example.com", "new@example.com"])
        let base2 = SettingsSync.firstBase(localIsNewer: true, local: newer, remote: older)
        XCTAssertEqual(Set(SettingsSync.merge(winner: newer, other: older, base: base2).blockedSenders), ["ads@example.com", "new@example.com"])
    }

    // L3: only a NEW mail from someone else wakes a snooze — not a known one dated in the future.
    func testSnoozeWakesOnlyOnANewMail() {
        let now = Date(timeIntervalSince1970: 10_000)
        let fast = mail("<1@x>", uid: 1, date: now.addingTimeInterval(600))          // the sender's clock runs 10 minutes fast
        let c = Conversation(id: "t1", messages: [fast])
        let e = SnoozeEntry(threadKey: "t1", until: now.addingTimeInterval(86400), setAt: now, seen: SnoozeRules.seen(c))
        XCTAssertFalse(SnoozeRules.replyCame(e, in: c, own: ["me@example.com"]))
        let mine = Conversation(id: "t1", messages: [fast, mail("<2@x>", uid: 2, from: "me@example.com")])
        XCTAssertFalse(SnoozeRules.replyCame(e, in: mine, own: ["me@example.com"]))
        let replied = Conversation(id: "t1", messages: [fast, mail("<3@x>", uid: 3, date: now.addingTimeInterval(-60))])
        XCTAssertTrue(SnoozeRules.replyCame(e, in: replied, own: ["me@example.com"]))
    }

    // L4: on an iCloud account a "pass" from another provider's checker, or one below the top run, is not believed.
    func testOnlyTheOwnProvidersTopLinesAreTrusted() {
        let forged: [(name: String, value: String)] = [("Authentication-Results", "spf.icloud.com; spf=fail"),
                                                       ("Authentication-Results", "mx.google.com; dkim=pass")]
        XCTAssertEqual(EngineHeaders.authResults(from: forged, kind: .icloud), "spf.icloud.com; spf=fail")
        let below: [(name: String, value: String)] = [("Authentication-Results", "mx.google.com; dmarc=fail"),
                                                      ("Authentication-Results", "relay.example.net; none"),
                                                      ("Authentication-Results", "mx2.google.com; dmarc=pass")]
        XCTAssertEqual(EngineHeaders.authResults(from: below, kind: .gmail), "mx.google.com; dmarc=fail")
    }

    // L7: a failed password move names the accounts and says nothing changed only when that is true.
    func testPasswordMoveWordsNameTheAccounts() {
        XCTAssertEqual(SecurityWords.passwordsMoved(toThisDevice: true, failed: [], notPutBack: [], device: "this Mac"), "Passwords are now kept on this Mac only.")
        let w = SecurityWords.passwordsMoved(toThisDevice: true, failed: ["Gmail"], notPutBack: [], device: "this Mac")
        XCTAssertTrue(w.contains("Gmail") && w.contains("Nothing was changed"))
        let half = SecurityWords.passwordsMoved(toThisDevice: false, failed: ["Gmail"], notPutBack: ["iCloud"], device: "this Mac")
        XCTAssertTrue(half.contains("iCloud is now kept in your iCloud Keychain") && !half.contains("Nothing was changed"))
    }
}
