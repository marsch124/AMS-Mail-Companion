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
    func testQuoteFolderSplitsHTML() {
        let a = QuoteFolder.splitHTML("<div>Hej!</div><div>On 9 Sep, Anna wrote:</div><blockquote type=\"cite\">old</blockquote>")
        XCTAssertTrue(a.fresh.contains("Hej!")); XCTAssertFalse(a.fresh.contains("old")); XCTAssertNotNil(a.quoted)
        let b = QuoteFolder.splitHTML("<p>Thanks</p><hr><div><b>Från:</b> Anna</div><p>older</p>")
        XCTAssertEqual(b.fresh, "<p>Thanks</p>"); XCTAssertNotNil(b.quoted)
        let c = QuoteFolder.splitHTML("<blockquote>only a quote</blockquote>")   // nothing new: no fold
        XCTAssertNil(c.quoted)
        XCTAssertNil(QuoteFolder.splitHTML("<p>Plain mail</p>").quoted)
    }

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

    // 9
    func testParagonLinkSurvivesAwkwardSubjectsAndIDs() throws {
        let id = "<a+b&c%20 d@example.com>"
        XCTAssertEqual(ParagonLink.messageID(from: ParagonLink.mailLink(messageID: id)), id)
        let m = mail(id, "Plan [v2] (draft) & more", from: anna)
        let capture = ParagonLink.captureLink(for: m)
        let text = try XCTUnwrap(URLComponents(url: capture, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value)
        XCTAssertTrue(text.hasPrefix("Plan (v2) (draft) & more — from Anna Berg [Open the mail]("))
        let address = try XCTUnwrap(text.components(separatedBy: "](").last?.dropLast())
        XCTAssertEqual(ParagonLink.messageID(from: try XCTUnwrap(URL(string: String(address)))), id)
        XCTAssertFalse(address.contains(")")); XCTAssertFalse(address.contains(" "))
    }

    // 0.23 Copy link: the same link as PARAGON's, one word (AMS File Mate refuses spaces), found again; no Message-ID = nothing copied.
    func testCopyLinkIsThePARAGONLinkAndOpensTheMailAgain() throws {
        let id = "<a+b&c%20 d@example.com>"
        let text = try XCTUnwrap(ParagonLink.copyText(for: mail(id, "Invoice", from: anna)))
        XCTAssertTrue(text.hasPrefix("amsmailcompanion://m?id="))
        XCTAssertFalse(text.contains(" ")); XCTAssertFalse(text.contains("\n"))
        XCTAssertEqual(ParagonLink.messageID(from: try XCTUnwrap(URL(string: text))), id)
        XCTAssertFalse(text.contains("+"))
        XCTAssertNil(ParagonLink.copyText(for: mail("  ", "No id", from: anna)))
        XCTAssertEqual(MailAction.defaultKeys[.copyLink], KeyStroke("l"))
        for p in KeyPreset.allCases { var s = AppSettings(); KeyRules.apply(p, in: &s); XCTAssertTrue(KeyRules.clashes(in: s).isEmpty, p.title) }
    }

    func testSendToSubscriptionsLinkEncodesStrictlyAndCaps() throws {
        let long = String(repeating: "x", count: 400)
        let m = mail("<a+b@example.com>", "Pay & save = 100% #1 + more", from: Person(name: "Shop & Co", address: "hi@example.com"))
        let url = try XCTUnwrap(SubscriptionsLink.addCheckURL(for: m)).absoluteString
        XCTAssertTrue(url.hasPrefix("amssubscriptions://addcheck?link=amsmailcompanion%3A%2F%2Fm%3Fid%3D"))
        let comps = try XCTUnwrap(URLComponents(string: url)?.queryItems)
        XCTAssertEqual(comps.map(\.name), ["link", "from", "subject"])
        XCTAssertEqual(comps[2].value, "Pay & save = 100% #1 + more")
        XCTAssertEqual(comps[1].value, "Shop & Co <hi@example.com>")
        XCTAssertEqual(comps[0].value, ParagonLink.copyText(for: m))
        let query = String(url.drop(while: { $0 != "?" }).dropFirst())
        XCTAssertEqual(query.filter { $0 == "&" }.count, 2); XCTAssertEqual(query.filter { $0 == "=" }.count, 3)
        XCTAssertFalse(query.contains("+")); XCTAssertFalse(query.contains("#")); XCTAssertFalse(query.contains(" "))
        let capped = try XCTUnwrap(SubscriptionsLink.addCheckURL(for: mail("<c@example.com>", long, from: Person(name: long, address: "a@example.com"))))
        let q = try XCTUnwrap(URLComponents(url: capped, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(q[1].value?.count, 300); XCTAssertEqual(q[2].value?.count, 300)
        XCTAssertNil(SubscriptionsLink.addCheckURL(for: mail(" ", "No id", from: anna)))
        XCTAssertEqual(MailAction.defaultKeys[.sendToSubscriptions], KeyStroke("l", shift: true))
        for p in KeyPreset.allCases { var s = AppSettings(); KeyRules.apply(p, in: &s); XCTAssertTrue(KeyRules.clashes(in: s).isEmpty, p.title) }
    }
}
