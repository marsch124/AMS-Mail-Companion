import XCTest
@testable import MailCompanionCore

final class KeyRulesTests: XCTestCase {
    func testStrokeNormalises() {
        XCTAssertEqual(KeyRules.stroke(key: "R", shift: true), KeyStroke("r", shift: true))
        XCTAssertEqual(KeyRules.stroke(key: "?", shift: false), KeyStroke("?", shift: true))
        XCTAssertEqual(KeyRules.stroke(key: "?", shift: true), KeyStroke("?", shift: true))
        XCTAssertEqual(KeyRules.stroke(key: "/", shift: true), KeyStroke("/"))
        XCTAssertEqual(KeyRules.stroke(key: "/", shift: true, command: true), KeyStroke("?", shift: true, command: true))   // ⇧⌘?
        XCTAssertEqual(MailAction.defaultKeys[.showKeys], KeyStroke("?", shift: true, command: true))
        XCTAssertEqual(KeyRules.stroke(key: "#", shift: true), KeyStroke("#"))
        XCTAssertEqual(KeyRules.stroke(key: "\r"), KeyStroke("return"))
        XCTAssertEqual(KeyRules.stroke(key: "\u{1b}"), KeyStroke("escape"))
        XCTAssertEqual(KeyRules.stroke(key: "\u{7f}", command: true), KeyStroke("delete", command: true))
        XCTAssertEqual(KeyRules.stroke(key: "\u{F701}"), KeyStroke("down"))
        XCTAssertEqual(KeyRules.stroke(key: " "), KeyStroke("space"))
    }
    func testActionLookup() {
        let s = AppSettings()
        XCTAssertEqual(KeyRules.action(for: KeyStroke("r"), in: s), .reply)
        XCTAssertEqual(KeyRules.action(for: KeyStroke("r", shift: true), in: s), .replyAll)
        XCTAssertEqual(KeyRules.action(for: KeyStroke("k", command: true), in: s), .commandBox)
        XCTAssertNil(KeyRules.action(for: KeyStroke("y"), in: s))
    }
    func testNoClashesByDefault() { XCTAssertTrue(KeyRules.clashes(in: AppSettings()).isEmpty) }
    func testClashFoundAndChangedKeyWins() {
        var s = AppSettings(); KeyRules.setKey(KeyStroke("a"), for: .star, in: &s)
        XCTAssertEqual(KeyRules.clashes(in: s)[KeyStroke("a")], [.putAway, .star])
        XCTAssertEqual(KeyRules.action(for: KeyStroke("a"), in: s), .star)
    }
    func testAllowed() {
        XCTAssertFalse(KeyRules.isAllowed(KeyStroke("tab")))
        XCTAssertFalse(KeyRules.isAllowed(KeyStroke("q", command: true)))
        for k in ["w", "h", "m", "c", "v", "x", "a", "z"] { XCTAssertFalse(KeyRules.isAllowed(KeyStroke(k, command: true)), k) }
        XCTAssertFalse(KeyRules.isAllowed(KeyStroke(",", command: true), for: .reply))
        XCTAssertTrue(KeyRules.isAllowed(KeyStroke(",", command: true), for: .settings))
        XCTAssertTrue(KeyRules.isAllowed(KeyStroke("r", option: true)))
        XCTAssertTrue(KeyRules.isAllowed(KeyStroke("q", shift: true, command: true)))
        XCTAssertTrue(KeyRules.isAllowed(KeyStroke("x")))
        XCTAssertFalse(KeyRules.isAllowed(KeyStroke("")))
        // 0.21: ⌘N only for Write, ⌘F only for Search, ⌘P ⌘S ⌘O never; Search starts on ⌘F (no Shift on a Swedish keyboard)
        XCTAssertTrue(KeyRules.isAllowed(KeyStroke("n", command: true), for: .newMail))
        XCTAssertFalse(KeyRules.isAllowed(KeyStroke("n", command: true), for: .reply))
        XCTAssertTrue(KeyRules.isAllowed(KeyStroke("f", command: true), for: .search))
        XCTAssertFalse(KeyRules.isAllowed(KeyStroke("f", command: true), for: .forward))
        for k in ["p", "s", "o"] { XCTAssertFalse(KeyRules.isAllowed(KeyStroke(k, command: true), for: .star), k) }
        XCTAssertEqual(MailAction.defaultKeys[.search], KeyStroke("f", command: true))
        XCTAssertNotNil(KeyRules.refusal(KeyStroke("q", command: true)))
    }
    func testSetKeyStoresOnlyChanges() {
        var s = AppSettings()
        KeyRules.setKey(KeyStroke("y"), for: .reply, in: &s)
        XCTAssertEqual(s.key(for: .reply), KeyStroke("y"))
        KeyRules.setKey(KeyStroke("r"), for: .reply, in: &s)
        XCTAssertTrue(s.keys.isEmpty)
        KeyRules.setKey(KeyStroke("y"), for: .reply, in: &s); KeyRules.setKey(nil, for: .reply, in: &s)
        XCTAssertTrue(s.keys.isEmpty)
    }
    func testUnbindAndReset() {
        var s = AppSettings(); KeyRules.unbind(.star, in: &s)
        XCTAssertNil(KeyRules.key(for: .star, in: s)); XCTAssertNil(KeyRules.action(for: KeyStroke("s"), in: s))
        XCTAssertTrue(KeyRules.isChanged(.star, in: s))
        KeyRules.reset(.star, in: &s); XCTAssertEqual(KeyRules.key(for: .star, in: s), KeyStroke("s"))
        KeyRules.setKey(KeyStroke("y"), for: .reply, in: &s); KeyRules.reset(in: &s); XCTAssertTrue(s.keys.isEmpty)
    }
    func testGmailSetHasNoClashes() {
        var s = AppSettings(); KeyRules.apply(.gmail, in: &s)
        XCTAssertEqual(s.key(for: .newMail), KeyStroke("c")); XCTAssertEqual(s.key(for: .trash), KeyStroke("#"))
        XCTAssertEqual(s.key(for: .putAway), KeyStroke("e")); XCTAssertEqual(s.key(for: .replyAll), KeyStroke("a"))
        XCTAssertNil(KeyRules.key(for: .checkNow, in: s))              // its "c" went to Write
        XCTAssertNil(KeyRules.key(for: .everythingWithPerson, in: s))  // its "e" went to Put away
        XCTAssertTrue(KeyRules.clashes(in: s).isEmpty)
        XCTAssertEqual(KeyRules.currentPreset(in: s), .gmail)
    }
    func testAppleMailAndCompanionSets() {
        var s = AppSettings(); KeyRules.apply(.appleMail, in: &s)
        XCTAssertEqual(s.key(for: .newMail), KeyStroke("n", command: true))
        XCTAssertEqual(s.key(for: .putAway), KeyStroke("a", command: true, control: true))
        XCTAssertTrue(KeyRules.clashes(in: s).isEmpty)
        XCTAssertEqual(KeyRules.currentPreset(in: s), .appleMail)
        KeyRules.apply(.companion, in: &s); XCTAssertTrue(s.keys.isEmpty); XCTAssertEqual(KeyRules.currentPreset(in: s), .companion)
    }
    func testFilter() {
        XCTAssertEqual(KeyRules.filter("").count, MailAction.allCases.count)
        XCTAssertEqual(KeyRules.filter("rep").prefix(2), [.reply, .replyAll])
        XCTAssertEqual(KeyRules.filter("re all"), [.replyAll])
        XCTAssertEqual(KeyRules.filter("tra"), [.trash])
        XCTAssertTrue(KeyRules.filter("ward").contains(.forward))      // inside a word, after the word starts
        XCTAssertEqual(KeyRules.filter("arch").first, .putAway)
        XCTAssertTrue(KeyRules.filter("zzz").isEmpty)
    }
    func testGroupsCoverEveryActionOnce() {
        let all = KeyRules.groups.flatMap(\.actions)
        XCTAssertEqual(all.count, MailAction.allCases.count); XCTAssertEqual(Set(all), Set(MailAction.allCases))
    }
}


final class KeyRulesNewActionsTests: XCTestCase {
    func testNewActionsAreGroupedAndNoSetClashesWithThem() {
        let new: [MailAction] = [.goThrough, .blockSender, .unsubscribe, .statistics]
        let grouped = Set(KeyRules.groups.flatMap(\.actions))
        for a in new { XCTAssertTrue(grouped.contains(a), "\(a)") }
        for p in KeyPreset.allCases {
            var s = AppSettings(); KeyRules.apply(p, in: &s)
            XCTAssertTrue(KeyRules.clashes(in: s).isEmpty, "\(p)")
            for a in new where KeyRules.key(for: a, in: s) == nil { XCTFail("\(p) took the key of \(a)") }
        }
    }
}

final class ArrowKeyTests: XCTestCase {
    func testPlainArrowsWalkTheList() {
        XCTAssertEqual(KeyRules.arrowAction(for: KeyStroke("down")), .nextConversation)
        XCTAssertEqual(KeyRules.arrowAction(for: KeyStroke("up")), .previousConversation)
        XCTAssertNil(KeyRules.arrowAction(for: KeyStroke("down", shift: true)))
        XCTAssertNil(KeyRules.arrowAction(for: KeyStroke("j")))
    }

    func testAccountSwitchKeys() {
        XCTAssertEqual(MailAction.defaultKeys[.switchAccount], KeyStroke("i"))
        XCTAssertEqual(MailAction.defaultKeys[.firstInbox], KeyStroke("1", command: true))
        XCTAssertEqual(MailAction.defaultKeys[.secondInbox], KeyStroke("2", command: true))
        XCTAssertTrue(KeyRules.clashes(in: AppSettings()).isEmpty)
        for p in KeyPreset.allCases { var s = AppSettings(); KeyRules.apply(p, in: &s); XCTAssertEqual(s.keys[MailAction.switchAccount.rawValue], nil) }
    }

    func testEveryActionIsInExactlyOneKeysCard() {
        let all = KeyRules.cardGroups.flatMap(\.actions)
        XCTAssertEqual(Set(all), Set(MailAction.allCases))
        XCTAssertEqual(all.count, MailAction.allCases.count)
    }
}
