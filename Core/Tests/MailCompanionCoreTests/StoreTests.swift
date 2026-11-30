import XCTest
import GRDB
@testable import MailCompanionCore

final class StoreTests: XCTestCase {
    private let acc = "a1"
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func mail(_ uid: UInt32, folder: String = "INBOX", id: String? = nil, subject: String, from: Person = Demo.anna,
                      to: [Person] = [Demo.me], cc: [Person] = [], daysAgo: Double, thread: String = "", file: Bool = false,
                      preview: String = "", account: String? = nil) -> MailMessage {
        MailMessage(accountID: account ?? acc, folderPath: folder, uid: uid, messageID: id ?? "<m\(uid)-\(folder)@example.com>", threadID: thread,
                    subject: subject, from: from, to: to, cc: cc, date: t0.addingTimeInterval(-daysAgo * 86_400),
                    hasAttachment: file, preview: preview)
    }

    // MARK: One set of checks for both stores

    private func behaviour(_ s: MailStoring, rich: Bool = false, file: StaticString = #filePath, line: UInt = #line) throws {
        let inbox = acc + "|INBOX", boxes = acc + "|Receipts"
        // folders: replaced per account
        try s.save(folders: [MailFolder(accountID: acc, path: "INBOX", role: .inbox), MailFolder(accountID: acc, path: "Old")], account: acc)
        try s.save(folders: [MailFolder(accountID: "b", path: "INBOX", role: .inbox)], account: "b")
        try s.save(folders: [MailFolder(accountID: acc, path: "INBOX", role: .inbox), MailFolder(accountID: acc, path: "Receipts")], account: acc)
        XCTAssertEqual(try s.folders().map(\.id), ["b|INBOX", "a1|INBOX", "a1|Receipts"], file: file, line: line)
        XCTAssertEqual(try s.folders().last?.role, .other, file: file, line: line)

        let ferry = mail(1, subject: "Ferry at nine", daysAgo: 5, thread: "T1", preview: "Shall we take the ferry")
        let reply = mail(2, subject: "Re: Ferry at nine", from: Demo.jonas, to: [Demo.anna, Demo.me], daysAgo: 4, thread: "T1")
        let copy = mail(7, folder: "Receipts", id: reply.messageID, subject: "Re: Ferry at nine", from: Demo.jonas, daysAgo: 4, thread: "T1")
        let trip = mail(3, subject: "Weekend in Malmö", from: Person(name: "Nordic Rail", address: "tickets@nordicrail.example"), daysAgo: 2, file: true)
        let other = mail(4, subject: "Garden seeds", from: Person(name: "Garden shop", address: "shop@garden.example"), daysAgo: 1, account: "b")
        try s.save(messages: [ferry, reply, copy, trip, other])
        try s.save(messages: [trip])   // update, not duplicate

        XCTAssertEqual(try s.messages(inFolder: inbox).map(\.uid), [3, 2, 1], file: file, line: line)
        XCTAssertEqual(try s.messages(inFolder: boxes).map(\.uid), [7], file: file, line: line)
        XCTAssertEqual(try s.highestUID(inFolder: inbox), 3, file: file, line: line)
        XCTAssertNil(try s.highestUID(inFolder: "nothing"), file: file, line: line)
        XCTAssertEqual(try s.oldestDate(), ferry.date, file: file, line: line)
        // an update changes the stored mail
        var read = ferry; read.isRead = true; read.isStarred = true
        try s.save(messages: [read])
        XCTAssertEqual(try s.messages(inFolder: inbox).last, read, file: file, line: line)

        // conversation: all folders, each Message-ID once, oldest first
        let c = try XCTUnwrap(s.conversation(threadID: "T1"), file: file, line: line)
        XCTAssertEqual(c.messages.map(\.messageID), [ferry.messageID, reply.messageID], file: file, line: line)
        XCTAssertNil(try s.conversation(threadID: "none"), file: file, line: line)

        // everything with this person (from, or in To), any letter case
        XCTAssertEqual(Set(try s.messages(fromAddress: "ANNA@example.com").map(\.id)), Set([read, reply].map(\.id)), file: file, line: line)
        XCTAssertEqual(Set(try s.messages(fromAddress: "anna@example.com").map(\.id)), Set([read, reply].map(\.id)), file: file, line: line)
        XCTAssertEqual(try s.messages(fromAddress: "anna@example.com").first?.uid, 2, file: file, line: line)

        // bodies
        XCTAssertNil(try s.body(for: ferry.id), file: file, line: line)
        let body = MailBody(text: "We sail at nine from the harbour.", html: "<p>We sail</p>",
                            attachments: [MailAttachment(id: "2", filename: "map.pdf", mimeType: "application/pdf", size: 9)])
        try s.save(body: body, for: ferry.id)
        XCTAssertEqual(try s.body(for: ferry.id), body, file: file, line: line)

        // search: words, prefix, case, diacritics, phrase, filters, newest first
        func found(_ q: SearchQuery) throws -> [UInt32] { try s.search(q, limit: 50).map(\.uid) }
        XCTAssertEqual(Set(try found(.init(words: "ferr"))), [1, 2, 7], file: file, line: line)
        XCTAssertEqual(Set(try found(.init(words: "ferry"))), [1, 2, 7], file: file, line: line)
        XCTAssertEqual(try found(.init(words: "FERRY nine harbour")), [1], file: file, line: line)       // all words, body counts
        if rich {   // only the real store understands these (the memory store is a plain test double)
            XCTAssertEqual(try found(.init(words: "malmo")), [3], file: file, line: line)                    // diacritics
            XCTAssertEqual(try found(.init(words: "\"sail at nine\"")), [1], file: file, line: line)         // phrase
            XCTAssertEqual(try found(.init(words: "\"nine sail\"")), [], file: file, line: line)
        }
        XCTAssertEqual(try found(.init(words: "zzzz")), [], file: file, line: line)
        var q = SearchQuery(); q.from = "nordic"
        XCTAssertEqual(try found(q), [3], file: file, line: line)
        q = SearchQuery(); q.hasAttachment = true
        XCTAssertEqual(try found(q), [3], file: file, line: line)
        q = SearchQuery(); q.folderID = boxes
        XCTAssertEqual(try found(q), [7], file: file, line: line)
        q = SearchQuery(); q.accountID = "b"
        XCTAssertEqual(try found(q), [4], file: file, line: line)
        q = SearchQuery(words: "ferry"); q.after = t0.addingTimeInterval(-4.5 * 86_400)
        XCTAssertEqual(Set(try found(q)), [2, 7], file: file, line: line)
        q = SearchQuery(words: "ferry"); q.before = t0.addingTimeInterval(-4.5 * 86_400)
        XCTAssertEqual(try found(q), [1], file: file, line: line)
        XCTAssertEqual(try s.search(.init(words: "ferry"), limit: 1).count, 1, file: file, line: line)
        let all = try s.search(SearchQuery(), limit: 50)
        XCTAssertEqual(all.map(\.date), all.map(\.date).sorted(by: >), file: file, line: line)         // newest first

        // remove: gone from list, text and search
        try s.remove(messageIDs: [ferry.id])
        XCTAssertNil(try s.body(for: ferry.id), file: file, line: line)
        XCTAssertEqual(try found(.init(words: "harbour")), [], file: file, line: line)
        XCTAssertEqual(try s.messages(inFolder: inbox).map(\.uid), [3, 2], file: file, line: line)
    }

    func testMemoryStoreBehaviour() throws { try behaviour(MemoryStore()) }
    func testSQLiteStoreBehaviour() throws { try behaviour(try SQLiteStore.inMemory(), rich: true) }

    // MARK: SQLite only

    private func tempFile() -> String {
        NSTemporaryDirectory() + "mailstore-\(UUID().uuidString).sqlite"
    }

    func testFTS5IsAvailableInThisBuild() throws {
        let q = try DatabaseQueue()
        try q.write { db in
            try db.create(virtualTable: "probe", using: FTS5()) { $0.column("a") }
            try db.execute(sql: "INSERT INTO probe(a) VALUES ('hello')")
            XCTAssertEqual(try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM probe WHERE probe MATCH 'hel*'"), 1)
        }
    }

    func testMailIsStillThereAfterReopening() throws {
        let path = tempFile()
        defer { for e in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: path + e) } }
        do {
            let s = try SQLiteStore(path: path)
            try s.save(folders: [MailFolder(accountID: acc, path: "INBOX", role: .inbox)], account: acc)
            let m = mail(1, subject: "Harbour office invoice", daysAgo: 1)
            try s.save(messages: [m]); try s.save(body: MailBody(text: "Berth fee for June"), for: m.id)
        }
        let s = try SQLiteStore(path: path)
        XCTAssertEqual(try s.folders().count, 1)
        XCTAssertEqual(try s.messages(inFolder: acc + "|INBOX").count, 1)
        XCTAssertEqual(try s.search(.init(words: "berth"), limit: 5).count, 1)
        XCTAssertEqual(try s.stats().messages, 1); XCTAssertEqual(try s.stats().bodies, 1)
    }

    func testDamagedFileGivesClearErrorAndStaysUntouched() throws {
        let path = tempFile(); defer { try? FileManager.default.removeItem(atPath: path) }
        let junk = Data("this is not a database, it is somebody's precious bytes".utf8 + Data(repeating: 7, count: 4096))
        try junk.write(to: URL(fileURLWithPath: path))
        XCTAssertThrowsError(try SQLiteStore(path: path)) { error in
            XCTAssertTrue((error as? SQLiteStoreError)?.errorDescription?.contains("left untouched") == true)
        }
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path)), junk)
    }

    func testSearchStaysInStepAfterRemoveUpdateAndLateBody() throws {
        let s = try SQLiteStore.inMemory()
        let m = mail(1, subject: "Quarterly plan", daysAgo: 1)
        try s.save(messages: [m])
        XCTAssertEqual(try s.search(.init(words: "lighthouse"), limit: 5).count, 0)
        try s.save(body: MailBody(text: "Visit the lighthouse"), for: m.id)            // body arrives late
        XCTAssertEqual(try s.search(.init(words: "lighthouse"), limit: 5).count, 1)
        try s.save(body: MailBody(text: "Visit the museum"), for: m.id)               // body replaced
        XCTAssertEqual(try s.search(.init(words: "lighthouse"), limit: 5).count, 0)
        XCTAssertEqual(try s.search(.init(words: "museum"), limit: 5).count, 1)
        var changed = m; changed.subject = "Annual budget"
        try s.save(messages: [changed])                                               // subject changes, body stays
        XCTAssertEqual(try s.search(.init(words: "quarterly"), limit: 5).count, 0)
        XCTAssertEqual(try s.search(.init(words: "annual museum"), limit: 5).count, 1)
        try s.remove(messageIDs: [m.id])
        XCTAssertEqual(try s.search(.init(words: "museum"), limit: 5).count, 0)
        XCTAssertEqual(try s.stats().messages, 0); XCTAssertEqual(try s.stats().bodies, 0)
        // a body that comes before its mail is found once the mail arrives
        try s.save(body: MailBody(text: "early words"), for: m.id)
        try s.save(messages: [m])
        XCTAssertEqual(try s.search(.init(words: "early"), limit: 5).count, 1)
    }

    func testOddTypedTextNeverThrows() throws {
        let s = try SQLiteStore.inMemory()
        try s.save(messages: [mail(1, subject: "Re: C++ (draft) - plan*", daysAgo: 1)])
        let odd = ["\"", "\"\"", "*", "-", "(", ")", ":", "a:b", "-plan", "plan*", "(draft", "\"unclosed phrase", "AND", "OR NOT", "NEAR(a b)",
                   "subject:plan", "^plan", "'", "a\"b", "\u{201C}plan\u{201D}", "   ", "ö", "😀", "{", "\\", "%_"]
        for text in odd { XCTAssertNoThrow(try s.search(.init(words: text), limit: 10), "typed: \(text)") }
        XCTAssertEqual(try s.search(.init(words: "c++ (draft)"), limit: 5).count, 1)
        XCTAssertEqual(try s.search(.init(words: "-plan"), limit: 5).count, 1)
        XCTAssertEqual(try s.search(.init(words: "\"plan\""), limit: 5).count, 1)
    }

    func testSavingAndSearchingManyIsFast() throws {
        let s = try SQLiteStore.inMemory()
        let topics = ["ferry", "invoice", "garden", "meeting", "tickets", "holiday", "harbour", "receipt", "training", "contract"]
        let places = ["Malmö", "Norrköping", "Stockholm", "Gothenburg", "Uppsala"]
        let people = (0..<200).map { Person(name: "Person \($0)", address: "person\($0)@example.com") }
        var batch: [MailMessage] = []
        for i in 0..<20_000 {
            var m = mail(UInt32(i), folder: "F\(i % 8)", subject: "\(topics[i % 10]) \(places[i % 5]) note \(i)", from: people[i % 200],
                         daysAgo: Double(i) / 20, preview: "word\(i) about \(topics[(i / 3) % 10])")
            m.threadID = "T\(i / 4)"
            batch.append(m)
        }
        let saveStart = Date()
        try s.save(messages: batch.prefix(5_000).map { $0 })      // 5,000 in one call
        let saveTime = Date().timeIntervalSince(saveStart)
        try s.save(messages: Array(batch.dropFirst(5_000)))
        XCTAssertEqual(try s.stats().messages, 20_000)
        let start = Date()
        let hits = try s.search(.init(words: "ferr malmo"), limit: 100)
        let elapsed = Date().timeIntervalSince(start)
        print("SQLiteStore: saved 5,000 in \(String(format: "%.3f", saveTime)) s; search over 20,000 in \(String(format: "%.4f", elapsed)) s, \(hits.count) hits")
        XCTAssertEqual(hits.count, 100)
        XCTAssertTrue(hits.allSatisfy { $0.subject.hasPrefix("ferry Malmö") })
        XCTAssertEqual(hits.map(\.date), hits.map(\.date).sorted(by: >))
        XCTAssertLessThan(elapsed, 0.3)
    }

    func testStoreWorksFromManyThreadsAtOnce() throws {
        let s = try SQLiteStore(path: tempFile())
        DispatchQueue.concurrentPerform(iterations: 8) { n in
            for i in 0..<50 { try? s.save(messages: [mail(UInt32(n * 100 + i), subject: "thread test \(n)", daysAgo: 1)]); _ = try? s.search(.init(words: "thread"), limit: 5) }
        }
        XCTAssertEqual(try s.stats().messages, 400)
    }

    func testUnsubscribeFieldsAndUIDValidityKept() throws {
        for s in [try SQLiteStore.inMemory() as MailStoring, MemoryStore()] {
            var m = mail(1, subject: "News", daysAgo: 1)
            m.unsubscribe = "<https://news.example.com/u>"; m.unsubscribeOneClick = true
            try s.save(messages: [m, mail(2, subject: "Plain", daysAgo: 2)])
            let got = try s.messages(inFolder: acc + "|INBOX")
            XCTAssertEqual(got.first { $0.uid == 1 }?.unsubscribe, "<https://news.example.com/u>")
            XCTAssertEqual(got.first { $0.uid == 1 }?.unsubscribeOneClick, true)
            XCTAssertNil(got.first { $0.uid == 2 }?.unsubscribe); XCTAssertNil(got.first { $0.uid == 2 }?.unsubscribeOneClick)
            XCTAssertNil(try s.uidValidity(forFolder: "f"))
            try s.setUIDValidity(7, forFolder: "f"); try s.setUIDValidity(9, forFolder: "f")
            XCTAssertEqual(try s.uidValidity(forFolder: "f"), 9)
        }
    }

    /// A file made by 0.1 (only the first migration, with a mail in it) opens, keeps its mail, and gets the new columns.
    func testDatabaseFromVersion01OpensAndKeepsItsMail() throws {
        let path = NSTemporaryDirectory() + "mc-v01-\(UUID().uuidString).sqlite"
        defer { try? FileManager.default.removeItem(atPath: path) }
        do {
            let s = try SQLiteStore(path: path); try s.save(messages: [mail(1, subject: "Old mail", daysAgo: 3)])
        }
        // Make the file look like 0.1: remove the 0.2 columns' bookkeeping by rebuilding the table without them.
        let q = try DatabaseQueue(path: path)
        try q.write { db in
            try db.execute(sql: "DROP TABLE folder_state")
            try db.execute(sql: "ALTER TABLE messages DROP COLUMN unsubscribe")
            try db.execute(sql: "ALTER TABLE messages DROP COLUMN unsubscribeOneClick")
            try db.execute(sql: "DELETE FROM grdb_migrations WHERE identifier = 'v2-unsubscribe-uidvalidity'")
        }
        try q.close()
        let s = try SQLiteStore(path: path)               // runs the new step on the old file
        XCTAssertEqual(try s.messages(inFolder: acc + "|INBOX").map(\.subject), ["Old mail"])
        XCTAssertNil(try s.messages(inFolder: acc + "|INBOX").first?.unsubscribe)
        var m = mail(2, subject: "New", daysAgo: 1); m.unsubscribe = "<mailto:x@example.com>"
        try s.save(messages: [m])
        XCTAssertEqual(try s.stats().messages, 2)
        _ = try SQLiteStore(path: path)                   // a second open runs nothing again
    }
}
