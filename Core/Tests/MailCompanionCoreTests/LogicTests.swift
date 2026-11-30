import XCTest
@testable import MailCompanionCore

final class LogicTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let anna = Person(name: "Anna Berg", address: "anna@example.com")
    let jonas = Person(name: "Jonas Lind", address: "jonas@example.com")
    let me = Person(name: "Me", address: "me@example.com")
    let stranger = Person(name: "Shop", address: "shop@example.net")

    func mail(_ id: String, _ subject: String, from: Person, to: [Person] = [], cc: [Person] = [], days: Double = 0,
              reply: String? = nil, refs: [String] = [], folder: String = "INBOX", uid: UInt32 = 1) -> MailMessage {
        MailMessage(accountID: "a", folderPath: folder, uid: uid, messageID: id, inReplyTo: reply, references: refs,
                    subject: subject, from: from, to: to.isEmpty ? [me] : to, cc: cc, date: t0.addingTimeInterval(days * 86400))
    }

    // 1
    func testRootSubjectStripsEveryPrefix() {
        XCTAssertEqual(Threading.rootSubject("RE: Re[2]: Fwd: SV: Vs: Aw: WG:  Boat  trip"), "boat trip")
        XCTAssertEqual(Threading.rootSubject("Recipe for Re: nothing"), "recipe for re: nothing")
    }
    func testReplySeenBeforeParentEndsInOneConversation() {
        let parent = mail("<p@x>", "Plan", from: anna, days: 0)
        let reply = mail("<r@x>", "Re: Plan", from: jonas, days: 1, reply: "<p@x>", refs: ["<p@x>"])
        let late = mail("<l@x>", "Re: Plan", from: anna, days: 2, reply: "<r@x>", refs: ["<p@x>", "<r@x>"])
        let first = Threading.assign([reply])                       // the reply alone, parent not yet synced
        let known = Dictionary(uniqueKeysWithValues: first.map { ($0.messageID, $0.threadID) })
        let all = Threading.assign([reply, parent, late], known: known)
        XCTAssertEqual(Set(all.map(\.threadID)).count, 1)
        XCTAssertEqual(all.map(\.messageID), ["<p@x>", "<r@x>", "<l@x>"])   // oldest first
    }
    func testTwoKnownThreadsMergeWhenAMailLinksThem() {
        let a = mail("<a@x>", "One", from: anna), b = mail("<b@x>", "Two", from: jonas, days: 1)
        let bridge = mail("<c@x>", "Re: One", from: anna, days: 2, reply: "<a@x>", refs: ["<a@x>", "<b@x>"])
        let out = Threading.assign([bridge], known: ["<a@x>": "t:<a@x>", "<b@x>": "t:<b@x>"])
        XCTAssertEqual(out[0].threadID, "t:<a@x>")
        _ = (a, b)
    }
    func testNoLinksNeedsSubjectPersonAndThirtyDays() {
        let m1 = mail("<1@x>", "Lunch", from: anna, days: 0)
        let m2 = mail("<2@x>", "Re: Lunch", from: me, to: [anna], days: 3)
        let farAway = mail("<3@x>", "Lunch", from: anna, days: 40)
        let s1 = mail("<4@x>", "Invoice", from: anna, days: 0), s2 = mail("<5@x>", "Invoice", from: stranger, days: 1)
        let out = Threading.assign([m1, m2, farAway, s1, s2])
        func tid(_ id: String) -> String { out.first { $0.messageID == id }!.threadID }
        XCTAssertEqual(tid("<1@x>"), tid("<2@x>"))
        XCTAssertNotEqual(tid("<1@x>"), tid("<3@x>"))
        XCTAssertNotEqual(tid("<4@x>"), tid("<5@x>"))
    }

    // 2
    func testQuoteFolderSplitsAllKinds() {
        XCTAssertEqual(QuoteFolder.split("Sounds good\n\n> old\n> older").fresh, "Sounds good")
        let en = QuoteFolder.split("Yes!\n\nOn Mon, 3 Mar 2027 at 09:00, Anna Berg\n<anna@example.com> wrote:\n> hi")
        XCTAssertEqual(en.fresh, "Yes!"); XCTAssertTrue(en.quoted!.hasPrefix("On Mon"))
        XCTAssertEqual(QuoteFolder.split("Tack!\nDen 3 mars 2027 kl. 09:00 skrev Anna Berg <anna@example.com>:\nhej").fresh, "Tack!")
        XCTAssertEqual(QuoteFolder.split("Danke\nAm 03.03.2027 um 09:00 schrieb Anna Berg:\nhallo").fresh, "Danke")
        XCTAssertEqual(QuoteFolder.split("Ok\n-----Original Message-----\nFrom: x\nhi").fresh, "Ok")
        XCTAssertEqual(QuoteFolder.split("Ok\n\nFrån: Anna\nSkickat: den 3 mars\nTill: me\nÄmne: x\nhej").fresh, "Ok")
        XCTAssertEqual(QuoteFolder.split("Ok\n________________________________\nVon: Anna\nGesendet: Montag\nAn: me").fresh, "Ok")
        XCTAssertEqual(QuoteFolder.split("See below\nBegin forwarded message:\nFrom: Anna\nhi").fresh, "See below")
        XCTAssertEqual(QuoteFolder.split("Plain text only").quoted, nil)
    }
    func testQuoteFolderNeverReturnsEmptyFresh() {
        let p = QuoteFolder.split("> only quoted\n> more")
        XCTAssertEqual(p.fresh, "> only quoted\n> more"); XCTAssertNil(p.quoted)
        XCTAssertEqual(QuoteFolder.preview("Hello\n  there\n\n> q"), "Hello there")
        XCTAssertEqual(QuoteFolder.preview(String(repeating: "word ", count: 100), max: 20).count, 20)
    }

    // 3
    func testFolderMatcherWordStartInsideWordAndOrder() {
        let f = ["Leisure/Travel 2027", "Sport/Training plans", "House/Contracts", "Money/Tax transcripts"]
            .map { MailFolder(accountID: "a", path: $0) }
        let hits = FolderMatcher.hits(for: "tra", in: f)
        XCTAssertEqual(hits.map(\.folder.name), ["Tax transcripts", "Training plans", "Travel 2027", "Contracts"])
        XCTAssertEqual(String(hits[2].folder.name[hits[2].matched[0]]), "Tra")
        XCTAssertEqual(FolderMatcher.hits(for: "tax tr", in: f).map(\.folder.name), ["Tax transcripts"])
        XCTAssertEqual(FolderMatcher.hits(for: "leis", in: f).map(\.folder.name), ["Travel 2027"])   // parent name
        let recent = FolderMatcher.hits(for: "", in: f, recent: [f[1].id], suggested: [f[3].id])
        XCTAssertEqual(recent.map(\.folder.name), ["Tax transcripts", "Training plans", "Contracts", "Travel 2027"])
        XCTAssertTrue(recent[0].isSuggested)
        XCTAssertEqual(FolderMatcher.pathLabel(f[0], accountName: "iCloud"), "iCloud · Leisure")
    }

    // 4
    func testSearchQueryParse() {
        let q = SearchQuery.parse(#"ferry from:anna has:file after:2026-01-31 before:2026-03-01 "boat trip" x:y in:travel"#)
        XCTAssertEqual(q.words, #"ferry "boat trip" x:y"#)
        XCTAssertEqual(q.from, "anna"); XCTAssertTrue(q.hasAttachment)
        let cal = Calendar(identifier: .gregorian)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: q.after!).month, 1)
        XCTAssertEqual(cal.dateComponents([.year, .month, .day], from: q.before!).day, 1)
        XCTAssertEqual(SearchQuery.folderWords(in: #"in:"book club" tickets"#), "book club")
        XCTAssertEqual(SearchQuery.folderWords(in: "in:travel"), "travel")
        XCTAssertNil(SearchQuery.folderWords(in: "plain"))
        XCTAssertEqual(SearchQuery.parse("after:soon").words, "after:soon")
    }

    // 5
    func testSenderSuggestionsSkipSystemFolders() throws {
        let store = MemoryStore()
        let folders = [MailFolder(accountID: "a", path: "INBOX", role: .inbox), MailFolder(accountID: "a", path: "Trash", role: .trash),
                       MailFolder(accountID: "a", path: "House"), MailFolder(accountID: "a", path: "Leisure")]
        try store.save(folders: folders, account: "a")
        var uid: UInt32 = 0
        func put(_ folder: String, _ from: Person) { uid += 1; try! store.save(messages: [mail("<s\(uid)@x>", "S", from: from, folder: folder, uid: uid)]) }
        for _ in 0..<5 { put("INBOX", anna) }
        for _ in 0..<4 { put("Trash", anna) }
        for _ in 0..<3 { put("House", anna) }
        put("Leisure", anna); put("Leisure", anna); put("House", jonas)
        XCTAssertEqual(SenderSuggestions.folderIDs(for: anna, in: store), ["a|House", "a|Leisure"])
        XCTAssertEqual(SenderSuggestions.folderIDs(for: anna, in: store, limit: 1), ["a|House"])
    }

<<<<<<< HEAD
    // 7
    func testKeyMapClashesAndLookup() {
        var s = AppSettings()
        XCTAssertTrue(KeyMap.clashes(in: s).isEmpty)
        s.keys[MailAction.star.rawValue] = KeyStroke("r")
        XCTAssertEqual(Set(KeyMap.clashes(in: s)[KeyStroke("r")]!), [.reply, .star])
        XCTAssertEqual(KeyMap.action(for: KeyStroke("m"), in: s), .move)
        XCTAssertEqual(KeyMap.action(for: KeyStroke("r", shift: true), in: s), .replyAll)
        XCTAssertNil(KeyMap.action(for: KeyStroke("s"), in: s))
=======
    // 6
    func testComposeChecks() {
        XCTAssertTrue(ComposeChecks.mentionsAttachment("Please see the attached plan"))
        XCTAssertTrue(ComposeChecks.mentionsAttachment("Jag bifogar kvittot"))
        XCTAssertTrue(ComposeChecks.mentionsAttachment("Anbei die Rechnung"))
        XCTAssertFalse(ComposeChecks.mentionsAttachment("Thanks\n\nOn Mon, 3 Mar 2027, Anna wrote:\n> see attached"))
        XCTAssertFalse(ComposeChecks.mentionsAttachment("Lunch at noon?"))
        var m = OutgoingMail(accountID: "a", text: "see attached")
        XCTAssertEqual(ComposeChecks.problems(m), ["No one to send to", "No subject", "You mention an attachment but none is added"])
        m.to = [anna]; m.subject = "Hi"; m.attachmentPaths = ["/tmp/x.pdf"]
        XCTAssertEqual(ComposeChecks.problems(m), [])
    }

    // 8
    func testDraftingReplyAndForward() {
        let boss = Person(name: "Jonas Lind", address: "JONAS@example.com")
        var m = mail("<m@x>", "Re: Boat trip", from: anna, to: [me, boss], cc: [Person(address: "Me@Example.com"), stranger], days: 0, reply: "<p@x>", refs: ["<p@x>"])
        m.uid = 9
        let body = MailBody(text: "Hi\n\n> older")
        let r = Drafting.reply(to: m, body: body, all: false, me: ["me@example.com"])
        XCTAssertEqual(r.to.map(\.address), ["anna@example.com"]); XCTAssertTrue(r.cc.isEmpty)
        XCTAssertEqual(r.subject, "Re: Boat trip")
        XCTAssertEqual(r.inReplyTo, "<m@x>"); XCTAssertEqual(r.references, ["<p@x>", "<m@x>"])
        XCTAssertTrue(r.text.contains(" wrote:\n> Hi\n>\n>> older"))
        XCTAssertTrue(r.text.contains(", Anna Berg wrote:"))
        let all = Drafting.reply(to: m, body: body, all: true, me: ["me@example.com"])
        XCTAssertEqual(all.to.map(\.address), ["anna@example.com", "JONAS@example.com"])
        XCTAssertEqual(all.cc.map(\.address), ["shop@example.net"])
        let f = Drafting.forward(m, body: body)
        XCTAssertEqual(f.subject, "Fwd: Re: Boat trip"); XCTAssertTrue(f.to.isEmpty)
        XCTAssertEqual(Drafting.forward(mail("<z@x>", "Fwd: Hello", from: anna), body: nil).subject, "Fwd: Hello")
        XCTAssertEqual(f.inReplyTo, "<m@x>")
>>>>>>> wt-settings
    }

    // 9
    func testParagonLinkSurvivesAwkwardSubjectsAndIDs() throws {
        let id = "<a+b&c%20 d@example.com>"
        XCTAssertEqual(ParagonLink.messageID(from: ParagonLink.mailLink(messageID: id)), id)
        let m = mail(id, "Plan [v2] (draft) & more", from: anna)
        let capture = ParagonLink.captureLink(for: m)
        let text = try XCTUnwrap(URLComponents(url: capture, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value)
        XCTAssertTrue(text.contains("[Mail from Anna Berg: Plan (v2) (draft) & more]("))
        let address = try XCTUnwrap(text.components(separatedBy: "](").last?.dropLast())
        XCTAssertEqual(ParagonLink.messageID(from: try XCTUnwrap(URL(string: String(address)))), id)
        XCTAssertFalse(address.contains(")")); XCTAssertFalse(address.contains(" "))
    }
}
