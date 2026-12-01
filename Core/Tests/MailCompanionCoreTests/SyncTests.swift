import XCTest
@testable import MailCompanionCore

/// A fake server: mails per folder path, newest uid highest. Invented data only.
final class FakeServer: MailTransport, MailUIDListing, @unchecked Sendable {
    let account: MailAccount
    var mails: [String: [MailMessage]] = [:]
    var folderList: [MailFolder]
    init(account: MailAccount) {
        self.account = account
        folderList = [MailFolder(accountID: account.id, path: "INBOX", role: .inbox),
                      MailFolder(accountID: account.id, path: "Sent Messages", role: .sent),
                      MailFolder(accountID: account.id, path: "Archive", role: .archive)]
    }
    func add(_ folder: String, uid: UInt32, id: String, subject: String = "Hello", replyTo: String? = nil, read: Bool = false, hoursAgo: Double = 1) {
        mails[folder, default: []].append(MailMessage(accountID: account.id, folderPath: folder, uid: uid, messageID: id, inReplyTo: replyTo,
            references: replyTo.map { [$0] } ?? [], subject: subject, from: Person(name: "Anna Berg", address: "anna@example.com"),
            date: Date().addingTimeInterval(-hoursAgo * 3600), isRead: read))
    }
    var folderCalls = 0, folderListFails = false
    func folders() async throws -> [MailFolder] {
        folderCalls += 1
        if folderListFails { throw CocoaError(.fileReadUnknown) }
        return folderList
    }
    func summaries(in folder: MailFolder, afterUID: UInt32?, limit: Int) async throws -> [MailMessage] {
        if afterUID == nil { wholeWindowFetches += 1 }
        let all = (mails[folder.path] ?? []).sorted { $0.uid < $1.uid }
        guard let after = afterUID else { return Array(all.suffix(limit)) }
        return all.filter { $0.uid > after }
    }
    func uids(in folder: MailFolder) async throws -> [UInt32] { (mails[folder.path] ?? []).map(\.uid) }
    var wholeWindowFetches = 0
    func body(of message: MailMessage) async throws -> MailBody { MailBody(text: "") }
    func move(_ messages: [MailMessage], to folder: MailFolder) async throws {}
    func setRead(_ read: Bool, _ messages: [MailMessage]) async throws {}
    func setStarred(_ starred: Bool, _ messages: [MailMessage]) async throws {}
    func send(_ mail: OutgoingMail, from account: MailAccount) async throws {}
    func saveDraft(_ mail: OutgoingMail, from account: MailAccount) async throws {}
    func attachmentData(_ attachment: MailAttachment, of message: MailMessage) async throws -> Data { Data() }
}

final class SyncTests: XCTestCase {
    let account = MailAccount.icloud(address: "me@example.com")

    func testFolderListIsReadOnlyWhenAskedAndAFailedListingUsesTheRememberedFolders() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("INBOX", uid: 1, id: "<a@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store, listFolders: false)   // nothing remembered: asks anyway
        XCTAssertEqual(server.folderCalls, 1)
        server.add("INBOX", uid: 2, id: "<b@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store, listFolders: false)   // remembered: does not ask
        XCTAssertEqual(server.folderCalls, 1)
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").count, 2)
        server.folderListFails = true
        server.add("INBOX", uid: 3, id: "<c@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store, listFolders: true)    // the listing fails: mail still comes
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").count, 3)
        XCTAssertEqual(try store.folders().count, 3)
    }

    func testFirstLoadFailsWhenNoFoldersAreKnown() async throws {
        let server = FakeServer(account: account); server.folderListFails = true
        do { try await Syncer.sync(account: account, transport: server, store: MemoryStore()); XCTFail("should throw") } catch {}
    }

    func testStatusWords() {
        XCTAssertEqual(SyncWords.status(problems: [], stillLoading: [], tries: 1, filed: "3 filed to Receipts", time: "14:02", checkKey: "C"),
                       "Up to date · checked 14:02 · 3 filed to Receipts")
        XCTAssertEqual(SyncWords.status(problems: [], stillLoading: ["Gmail"], tries: 1, filed: nil, time: "14:02", checkKey: "C"),
                       "Still loading Gmail for the first time — trying again in a minute")
        XCTAssertEqual(SyncWords.status(problems: [], stillLoading: ["Gmail"], tries: 5, filed: nil, time: "14:02", checkKey: "C"),
                       "Gmail could not be loaded yet. Press C to try again.")
        XCTAssertTrue(EngineFolders.hasUsualRoles([MailFolder(accountID: "a", path: "Sent", role: .sent), MailFolder(accountID: "a", path: "Bin", role: .trash)]))
        XCTAssertFalse(EngineFolders.hasUsualRoles([MailFolder(accountID: "a", path: "INBOX", role: .inbox)]))
    }

    func testFirstSyncLoadsInboxAndSecondOnlyTheNewMail() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("INBOX", uid: 1, id: "<a@example.com>"); server.add("INBOX", uid: 2, id: "<b@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        let inboxID = account.id + "|INBOX"
        XCTAssertEqual(try store.messages(inFolder: inboxID).count, 2)
        XCTAssertEqual(try store.folders().count, 3)
        server.add("INBOX", uid: 3, id: "<c@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        XCTAssertEqual(try store.messages(inFolder: inboxID).map(\.uid).sorted(), [1, 2, 3])
    }

    func testReplyJoinsTheConversationOfAMailInAnotherFolder() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("Sent Messages", uid: 1, id: "<q@example.com>", subject: "Boat", hoursAgo: 5)
        server.add("INBOX", uid: 1, id: "<r@example.com>", subject: "Re: Boat", replyTo: "<q@example.com>", hoursAgo: 1)
        try await Syncer.sync(account: account, transport: server, store: store, folderIDs: [account.id + "|Sent Messages"])
        try await Syncer.sync(account: account, transport: server, store: store)
        let inbox = try XCTUnwrap(store.messages(inFolder: account.id + "|INBOX").first)
        let conversation = try XCTUnwrap(store.conversation(threadID: inbox.threadID))
        XCTAssertEqual(conversation.messages.count, 2)
    }

    func testFlagChangesOnTheServerReachTheDeviceCopy() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("INBOX", uid: 1, id: "<a@example.com>", read: false)
        try await Syncer.sync(account: account, transport: server, store: store)
        server.mails["INBOX"]![0].isRead = true; server.mails["INBOX"]![0].isStarred = true
        try await Syncer.sync(account: account, transport: server, store: store)
        let m = try XCTUnwrap(store.messages(inFolder: account.id + "|INBOX").first)
        XCTAssertTrue(m.isRead); XCTAssertTrue(m.isStarred)
        XCTAssertFalse(m.threadID.isEmpty)
    }

    func testMailMovedAwayOnTheServerLeavesTheFolder() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("INBOX", uid: 1, id: "<a@example.com>"); server.add("INBOX", uid: 2, id: "<b@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        server.mails["INBOX"]!.removeAll { $0.uid == 1 }          // moved elsewhere by another device
        try await Syncer.sync(account: account, transport: server, store: store)
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").map(\.uid), [2])
    }

    func testReconcileRemovesOnlyWhatIsGone() throws {
        let store = MemoryStore(); let folder = MailFolder(accountID: account.id, path: "INBOX", role: .inbox)
        let m = { (uid: UInt32) in MailMessage(accountID: self.account.id, folderPath: "INBOX", uid: uid, messageID: "<\(uid)@example.com>", subject: "S", from: Person(address: "anna@example.com"), date: Date()) }
        try store.save(messages: [m(1), m(2), m(3)])
        let removed = try Syncer.reconcile(folder: folder, serverUIDs: [2, 3, 9], store: store)
        XCTAssertEqual(removed, [account.id + "|INBOX|1"])
        XCTAssertEqual(try store.messages(inFolder: folder.id).count, 2)
    }

    func testMoreThanAWindowOfNewMailIsFetchedWhole() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("INBOX", uid: 1, id: "<a@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        for u in 2...260 { server.add("INBOX", uid: UInt32(u), id: "<m\(u)@example.com>") }
        try await Syncer.sync(account: account, transport: server, store: store)
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").count, 260)
    }

    func testParentThatArrivesLateJoinsTheReplyAlreadyOnTheDevice() async throws {
        let server = FakeServer(account: account); let store = MemoryStore()
        server.add("Archive", uid: 1, id: "<q@example.com>", subject: "Boat", hoursAgo: 5)
        server.add("INBOX", uid: 1, id: "<r@example.com>", subject: "Re: Boat", replyTo: "<q@example.com>", hoursAgo: 1)
        try await Syncer.sync(account: account, transport: server, store: store)                                        // inbox first
        try await Syncer.sync(account: account, transport: server, store: store, folderIDs: [account.id + "|Archive"]) // parent later
        let reply = try XCTUnwrap(store.messages(inFolder: account.id + "|INBOX").first)
        XCTAssertEqual(try XCTUnwrap(store.conversation(threadID: reply.threadID)).messages.count, 2)
    }

    func testUIDValidityChangeDropsThatFoldersMailAndLoadsItAfresh() async throws {
        let server = ValidityServer(account: account)
        server.add("INBOX", uid: 1, id: "<a@example.com>"); server.add("INBOX", uid: 2, id: "<b@example.com>")
        server.add("Archive", uid: 1, id: "<c@example.com>")
        server.validity = ["INBOX": 100, "Archive": 5]
        let store = MemoryStore()
        let both = [account.id + "|INBOX", account.id + "|Archive"]
        try await Syncer.sync(account: account, transport: server, store: store, folderIDs: both)
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").count, 2)
        XCTAssertEqual(try store.uidValidity(forFolder: account.id + "|INBOX"), 100)
        // The server rebuilt INBOX: other validity, other mails with the same low uids. Archive is unchanged.
        server.mails["INBOX"] = []; server.add("INBOX", uid: 1, id: "<new@example.com>", subject: "After the rebuild")
        server.validity["INBOX"] = 101
        try await Syncer.sync(account: account, transport: server, store: store, folderIDs: both)
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").map(\.subject), ["After the rebuild"])
        XCTAssertEqual(try store.messages(inFolder: account.id + "|Archive").count, 1)
        XCTAssertEqual(try store.uidValidity(forFolder: account.id + "|INBOX"), 101)
        XCTAssertEqual(server.moved, 0)   // nothing was changed on the server
    }

    func testSameUIDValidityKeepsEverything() async throws {
        let server = ValidityServer(account: account); server.validity = ["INBOX": 100]
        server.add("INBOX", uid: 1, id: "<a@example.com>")
        let store = MemoryStore()
        try await Syncer.sync(account: account, transport: server, store: store)
        try await Syncer.sync(account: account, transport: server, store: store)
        XCTAssertEqual(try store.messages(inFolder: account.id + "|INBOX").count, 1)
    }
}

/// A fake server that also tells each folder's UIDVALIDITY.
final class ValidityServer: MailTransport, MailUIDListing, @unchecked Sendable {
    let inner: FakeServer
    var validity: [String: UInt32] = [:]
    var moved = 0
    var mails: [String: [MailMessage]] { get { inner.mails } set { inner.mails = newValue } }
    init(account: MailAccount) { inner = FakeServer(account: account) }
    func add(_ folder: String, uid: UInt32, id: String, subject: String = "Hello") { inner.add(folder, uid: uid, id: id, subject: subject) }
    func uidValidity(of folder: MailFolder) async throws -> UInt32? { validity[folder.path] }
    func folders() async throws -> [MailFolder] { try await inner.folders() }
    func summaries(in folder: MailFolder, afterUID: UInt32?, limit: Int) async throws -> [MailMessage] { try await inner.summaries(in: folder, afterUID: afterUID, limit: limit) }
    func uids(in folder: MailFolder) async throws -> [UInt32] { try await inner.uids(in: folder) }
    func body(of message: MailMessage) async throws -> MailBody { MailBody(text: "") }
    func move(_ messages: [MailMessage], to folder: MailFolder) async throws { moved += 1 }
    func setRead(_ read: Bool, _ messages: [MailMessage]) async throws { moved += 1 }
    func setStarred(_ starred: Bool, _ messages: [MailMessage]) async throws { moved += 1 }
    func send(_ mail: OutgoingMail, from account: MailAccount) async throws { moved += 1 }
    func saveDraft(_ mail: OutgoingMail, from account: MailAccount) async throws { moved += 1 }
    func attachmentData(_ attachment: MailAttachment, of message: MailMessage) async throws -> Data { Data() }
}

/// The same fake server, able to hand over only the flags (like IMAPTransport since 0.4).
final class FlagServer: MailFlagListing, MailUIDListing, @unchecked Sendable {
    let inner: FakeServer
    init(_ inner: FakeServer) { self.inner = inner }
    func flags(in folder: MailFolder, newest: Int) async throws -> [UInt32: MailFlags] {
        var out: [UInt32: MailFlags] = [:]
        for m in (inner.mails[folder.path] ?? []).sorted(by: { $0.uid < $1.uid }).suffix(newest) { out[m.uid] = MailFlags(isRead: m.isRead, isStarred: m.isStarred, isAnswered: m.isAnswered) }
        return out
    }
    func uids(in folder: MailFolder) async throws -> [UInt32] { try await inner.uids(in: folder) }
    func folders() async throws -> [MailFolder] { try await inner.folders() }
    func summaries(in folder: MailFolder, afterUID: UInt32?, limit: Int) async throws -> [MailMessage] { try await inner.summaries(in: folder, afterUID: afterUID, limit: limit) }
    func body(of message: MailMessage) async throws -> MailBody { MailBody(text: "") }
    func move(_ messages: [MailMessage], to folder: MailFolder) async throws {}
    func setRead(_ read: Bool, _ messages: [MailMessage]) async throws {}
    func setStarred(_ starred: Bool, _ messages: [MailMessage]) async throws {}
    func send(_ mail: OutgoingMail, from account: MailAccount) async throws {}
    func saveDraft(_ mail: OutgoingMail, from account: MailAccount) async throws {}
    func attachmentData(_ attachment: MailAttachment, of message: MailMessage) async throws -> Data { Data() }
}

final class FlagSyncTests: XCTestCase {
    func testAfterTheFirstLoadOnlyNewMailIsFetchedWholeAndFlagsStillUpdate() async throws {
        let account = MailAccount.icloud(address: "me@example.com")
        let fake = FakeServer(account: account); let server = FlagServer(fake); let store = MemoryStore()
        fake.add("INBOX", uid: 1, id: "<a@example.com>"); fake.add("INBOX", uid: 2, id: "<b@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        XCTAssertEqual(fake.wholeWindowFetches, 1)                         // the first load fetches the window once
        fake.mails["INBOX"]![0].isRead = true                              // read on the iPhone meanwhile
        fake.add("INBOX", uid: 3, id: "<c@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        XCTAssertEqual(fake.wholeWindowFetches, 1)                         // no second whole window
        let inbox = try store.messages(inFolder: account.id + "|INBOX")
        XCTAssertEqual(inbox.count, 3)
        XCTAssertEqual(inbox.first { $0.uid == 1 }?.isRead, true)
    }

    func testAMovedMailsStandInNumberNeverHidesARealNewMail() async throws {
        let account = MailAccount.icloud(address: "me@example.com")
        let fake = FakeServer(account: account); let server = FlagServer(fake); let store = MemoryStore()
        fake.add("INBOX", uid: 5, id: "<a@example.com>")
        try await Syncer.sync(account: account, transport: server, store: store)
        let inbox = try store.messages(inFolder: account.id + "|INBOX")
        // Moved on this Mac into Archive (empty on this Mac): it gets a stand-in number, not 1.
        try await DemoTransport(store: store, account: account).move(inbox, to: MailFolder(accountID: account.id, path: "Archive", role: .archive))
        XCTAssertNil(try store.highestUID(inFolder: account.id + "|Archive"))
        XCTAssertGreaterThan(try store.messages(inFolder: account.id + "|Archive")[0].uid, Syncer.standInBase)
    }
}
