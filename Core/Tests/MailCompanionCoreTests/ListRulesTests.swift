import XCTest
@testable import MailCompanionCore

final class ListRulesTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func mail(_ uid: UInt32, folder: String = "INBOX", account: String = "a1", subject: String, from: Person = Demo.anna,
                      to: [Person] = [Demo.me], daysAgo: Double, read: Bool = true, thread: String? = nil) -> MailMessage {
        MailMessage(accountID: account, folderPath: folder, uid: uid, messageID: "<m\(uid)-\(account)@example.com>", threadID: thread ?? "T\(uid)",
                    subject: subject, from: from, to: to, date: t0.addingTimeInterval(-daysAgo * 86_400), isRead: read)
    }
    private func conv(_ m: MailMessage) -> Conversation { Conversation(id: m.threadID, messages: [m]) }
    private func ids(_ list: [Conversation]) -> [String] { list.map(\.id) }

    // MARK: Sort

    private var sample: [Conversation] {
        [conv(mail(1, subject: "Re: Zebra plans", from: Demo.jonas, daysAgo: 3, read: false)),
         conv(mail(2, subject: "Apple pie", from: Demo.anna, daysAgo: 1, read: true)),
         conv(mail(3, subject: "Fwd: Mango", from: Person(name: "", address: "carl@example.com"), daysAgo: 2, read: false)),
         conv(mail(4, subject: "Banana", from: Demo.anna, daysAgo: 5, read: true))]
    }
    func testSortNewestAndOldest() {
        XCTAssertEqual(ids(ListRules.sorted(sample, by: .newest)), ["T2", "T3", "T1", "T4"])
        XCTAssertEqual(ids(ListRules.sorted(sample, by: .oldest)), ["T4", "T1", "T3", "T2"])
    }
    func testSortBySenderUsesNameOrAddress() {
        // Anna Berg (T2 newer than T4), carl@example.com, Jonas Lind
        XCTAssertEqual(ids(ListRules.sorted(sample, by: .sender)), ["T2", "T4", "T3", "T1"])
    }
    func testSortBySubjectSkipsReAndFwd() {
        // Apple, Banana, Mango, Zebra
        XCTAssertEqual(ids(ListRules.sorted(sample, by: .subject)), ["T2", "T4", "T3", "T1"])
    }
    func testNotReadFirstKeepsNewestFirstInsideEachGroup() {
        XCTAssertEqual(ids(ListRules.sorted(sample, by: .unreadFirst)), ["T3", "T1", "T2", "T4"])
    }

    // MARK: Both inboxes

    func testMergedInboxesNewestFirst() {
        let icloud = [mail(1, account: "ic", subject: "A", daysAgo: 4), mail(2, account: "ic", subject: "B", daysAgo: 1)]
        let gmail = [mail(1, account: "gm", subject: "C", daysAgo: 3), mail(2, account: "gm", subject: "D", daysAgo: 0.5)]
        XCTAssertEqual(ListRules.merged([icloud, gmail]).map(\.subject), ["D", "B", "C", "A"])
        XCTAssertTrue(ListRules.merged([]).isEmpty)
    }

    // MARK: Search in (both stores)

    private func searchBehaviour(_ s: MailStoring) throws {
        let carl = Person(name: "Carl Holm", address: "carl@example.com")
        try s.save(messages: [
            mail(1, subject: "Lighthouse tour", from: Demo.anna, to: [Demo.me], daysAgo: 3),
            mail(2, subject: "Dinner", from: carl, to: [Demo.me, Person(name: "Maja Strand", address: "maja@example.com")], daysAgo: 2),
            mail(3, subject: "Message from Lighthouse", from: Demo.jonas, to: [Demo.me], daysAgo: 1)])
        func found(_ words: String, _ f: SearchField) throws -> [UInt32] {
            var q = SearchQuery(words: words); q.field = f
            return try s.search(q, limit: 10).map(\.uid)
        }
        XCTAssertEqual(try found("lighthouse", .subject), [3, 1])
        XCTAssertEqual(try found("lighthouse", .from), [])
        XCTAssertEqual(try found("holm", .from), [2])
        XCTAssertEqual(try found("holm", .subject), [])
        XCTAssertEqual(try found("maja", .to), [2])
        XCTAssertEqual(try found("maja", .from), [])
        XCTAssertEqual(try found("lighthouse", .all), [3, 1])
        XCTAssertEqual(try found("maja", .all), [2])
        XCTAssertEqual(try found("holm", .all), [2])
    }
    func testSearchFieldInMemoryStore() throws { try searchBehaviour(MemoryStore()) }
    func testSearchFieldInSQLiteStore() throws {
        try searchBehaviour(try SQLiteStore(path: NSTemporaryDirectory() + "listrules-\(UUID().uuidString).sqlite"))
    }
    func testNewQueryDefaultsToEverything() {
        XCTAssertEqual(SearchQuery(words: "x").field, .all)
    }

    // MARK: Words and groups

    func testPlaceholderWords() {
        XCTAssertEqual(ListRules.placeholder(field: .all, folderName: nil), "Search all mail")
        XCTAssertEqual(ListRules.placeholder(field: .subject, folderName: "Inbox"), "Search subjects in Inbox")
        XCTAssertEqual(ListRules.placeholder(field: .from, folderName: nil), "Search senders in all folders")
        XCTAssertEqual(ListRules.placeholder(field: .all, folderName: "Receipts"), "Search in Receipts")
    }
    func testMoveGroupsByFolderKeepingOrder() {
        let a = mail(1, subject: "a", daysAgo: 1), b = mail(2, folder: "Old", subject: "b", daysAgo: 1)
        let c = mail(3, subject: "c", daysAgo: 1), d = mail(4, account: "a2", subject: "d", daysAgo: 1)
        let groups = ListRules.moveGroups([a, b, c, d])
        XCTAssertEqual(groups.map { $0.map(\.uid) }, [[1, 3], [2], [4]])
        XCTAssertTrue(ListRules.moveGroups([]).isEmpty)
    }

    // MARK: Settings

    func testOldSettingsFileGivesTheNewDefaults() throws {
        let s = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"undoSeconds": 30}"#.utf8))
        XCTAssertEqual(s.listSort, .newest); XCTAssertEqual(s.searchField, .all); XCTAssertEqual(s.searchPlace, .allFolders)
        let bad = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"listSort": "sideways", "searchField": 3}"#.utf8))
        XCTAssertEqual(bad.listSort, .newest); XCTAssertEqual(bad.searchField, .all)
    }
    func testNewSettingsSurviveAWriteAndRead() throws {
        var s = AppSettings(); s.listSort = .unreadFirst; s.searchField = .to; s.searchPlace = .thisFolder
        let back = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(s))
        XCTAssertEqual(back.listSort, .unreadFirst); XCTAssertEqual(back.searchField, .to); XCTAssertEqual(back.searchPlace, .thisFolder)
    }
}
