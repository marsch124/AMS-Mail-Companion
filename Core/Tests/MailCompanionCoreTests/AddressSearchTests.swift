import XCTest
@testable import MailCompanionCore

final class AddressSearchTests: XCTestCase {
    func testAddressSearch() throws {
        let s = try SQLiteStore(path: NSTemporaryDirectory() + "addr-\(UUID().uuidString).sqlite")
        let p = Person(name: "Helena Kurki", address: "helena.kurki@example.com")
        let m = MailMessage(accountID: "a", folderPath: "INBOX", uid: 1, messageID: "<1@x>", threadID: "", subject: "Hello", from: p, to: [Demo.me], cc: [], date: Date(), hasAttachment: false, preview: "")
        try s.save(messages: [m])
        for typed in ["helena.kurki@", "helena.kurki@example.com", "helena.kurki", "kurki@example", "helena kurki", "helena.k", "@example.com"] {
            let q = SearchQuery.parse(typed)
            XCTAssertEqual(try s.search(q, limit: 5).count, 1, typed)
        }
    }
}

final class ServerSearchRulesTests: XCTestCase {
    func testTermsFoldersAndKeep() {
        XCTAssertEqual(SearchQuery.serverTerms("helena.kurki@ \"boat trip\" ferry"), ["helena.kurki@", "boat trip", "ferry"])
        let g = [MailFolder(accountID: "g", path: "INBOX", role: .inbox), MailFolder(accountID: "g", path: "[Gmail]/All Mail", role: .archive), MailFolder(accountID: "g", path: "Trips")]
        let i = [MailFolder(accountID: "i", path: "INBOX", role: .inbox), MailFolder(accountID: "i", path: "Junk", role: .junk), MailFolder(accountID: "i", path: "Old")]
        XCTAssertEqual(SearchQuery.serverFolders(all: g + i, only: nil).map(\.id), ["g|[Gmail]/All Mail", "i|INBOX", "i|Old"])
        XCTAssertEqual(SearchQuery.serverFolders(all: g + i, only: ["g|Trips"]).map(\.id), ["g|Trips"])
        XCTAssertTrue(SearchQuery.keepsHit(uid: 5, folderTop: 9, folderKnown: true))
        XCTAssertFalse(SearchQuery.keepsHit(uid: 12, folderTop: 9, folderKnown: true))
        XCTAssertTrue(SearchQuery.keepsHit(uid: 12, folderTop: 3, folderKnown: false))
    }
}
