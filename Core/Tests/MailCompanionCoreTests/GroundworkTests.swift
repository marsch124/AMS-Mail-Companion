import XCTest
@testable import MailCompanionCore

final class GroundworkTests: XCTestCase {
    func testDemoConversationHoldsFourMailsOfThreePeople() throws {
        let store = Demo.store()
        let inbox = try store.messages(inFolder: Demo.icloud.id + "|INBOX")
        let boat = try XCTUnwrap(inbox.first { $0.subject == "Boat trip in June" })
        let conversation = try XCTUnwrap(store.conversation(threadID: boat.threadID))
        XCTAssertEqual(conversation.messages.count, 4)
        XCTAssertEqual(conversation.summary, "4 messages, 3 people")
    }
    func testParagonLinkLeadsBackToTheMail() throws {
        let m = Demo.messages()[0].0
        let capture = ParagonLink.captureLink(for: m)
        XCTAssertEqual(capture.scheme, "amspara")
        let text = try XCTUnwrap(URLComponents(url: capture, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value)
        let address = try XCTUnwrap(text.components(separatedBy: "](").last?.dropLast())
        XCTAssertEqual(ParagonLink.messageID(from: try XCTUnwrap(URL(string: String(address)))), m.messageID)
    }
    func testEveryActionHasAKeyAndNoTwoShareOne() {
        let keys = MailAction.allCases.compactMap { MailAction.defaultKeys[$0] }
        XCTAssertEqual(keys.count, MailAction.allCases.count)
        XCTAssertEqual(Set(keys).count, keys.count)
    }

    func testFolderNamesAreReadable() {
        XCTAssertEqual(MailboxNames.readable("&A6k- Legacy"), "Ω Legacy")
        XCTAssertEqual(MailboxNames.readable("Kn&AOQ-ckebr&APY-d"), "Knäckebröd")
        XCTAssertEqual(MailboxNames.readable("Tom &- Anna"), "Tom & Anna")
        XCTAssertEqual(MailboxNames.readable("Plain/Travel 2027"), "Plain/Travel 2027")
        XCTAssertEqual(MailFolder(accountID: "a", path: "01 Leisure/&A6k- Legacy").name, "Ω Legacy")
        XCTAssertEqual(MailFolder(accountID: "a", path: "&A6k- Legacy/Old").parents, ["Ω Legacy"])
    }
}
