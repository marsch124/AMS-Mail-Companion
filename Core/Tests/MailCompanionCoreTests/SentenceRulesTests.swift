import XCTest
@testable import MailCompanionCore

final class SentenceRulesTests: XCTestCase {
    var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; c.firstWeekday = 2; return c }()
    var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))! }
    func d(_ y: Int, _ m: Int, _ day: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day))! }
    func check(_ p: String, _ a: Date, _ b: Date, line: UInt = #line) {
        guard let r = TimePhrases.range(for: p, now: now, calendar: cal) else { return XCTFail("no range for \(p)", line: line) }
        XCTAssertEqual(r.after, a, p, line: line); XCTAssertEqual(r.before, b, p, line: line)
    }

    func testTimePhrases() {
        check("today", d(2026, 12, 1), d(2026, 12, 2))
        check("yesterday", d(2026, 11, 30), d(2026, 12, 1))
        check("this week", d(2026, 11, 30), d(2026, 12, 7))
        check("last week", d(2026, 11, 23), d(2026, 11, 30))
        check("this month", d(2026, 12, 1), d(2027, 1, 1))
        check("last month", d(2026, 11, 1), d(2026, 12, 1))
        check("this year", d(2026, 1, 1), d(2027, 1, 1))
        check("last year", d(2025, 1, 1), d(2026, 1, 1))
        check("last 3 days", d(2026, 11, 28), d(2026, 12, 2))
        check("last 2 weeks", d(2026, 11, 17), d(2026, 12, 2))
        check("last 3 months", d(2026, 9, 1), d(2026, 12, 2))
        check("in March", d(2026, 3, 1), d(2026, 4, 1))
        check("december", d(2026, 12, 1), d(2027, 1, 1))
        check("March 2025", d(2025, 3, 1), d(2025, 4, 1))
        check("2024", d(2024, 1, 1), d(2025, 1, 1))
        check("last spring", d(2026, 3, 1), d(2026, 6, 1))
        check("summer", d(2026, 6, 1), d(2026, 9, 1))
        check("autumn", d(2026, 9, 1), d(2026, 12, 1))
        check("winter", d(2026, 12, 1), d(2027, 3, 1))
        check("spring 2025", d(2025, 3, 1), d(2025, 6, 1))
        check("two years ago", d(2024, 1, 1), d(2025, 1, 1))
        XCTAssertNil(TimePhrases.range(for: "may", now: now, calendar: cal))
        XCTAssertNil(TimePhrases.range(for: "harbour office", now: now, calendar: cal))
    }

    func testLastMeansTheOneBeforeTheOneWeAreIn() {
        // Today is 1 Dec 2026: this winter has begun, so "last winter" is the one before; "winter" alone is this one.
        let last = TimePhrases.range(for: "last winter", now: now, calendar: cal)
        XCTAssertEqual(last?.after, d(2025, 12, 1)); XCTAssertEqual(last?.before, d(2026, 3, 1))
        XCTAssertEqual(TimePhrases.range(for: "winter", now: now, calendar: cal)?.after, d(2026, 12, 1))
        XCTAssertEqual(TimePhrases.range(for: "last december", now: now, calendar: cal)?.after, d(2025, 12, 1))
        XCTAssertEqual(TimePhrases.range(for: "last spring", now: now, calendar: cal)?.after, d(2026, 3, 1))
    }

    func testLooksLikeSentence() {
        XCTAssertTrue(SentenceRules.looksLikeSentence("the invoice from the harbour office"))
        XCTAssertFalse(SentenceRules.looksLikeSentence("from:anna ferry trip"))
        XCTAssertFalse(SentenceRules.looksLikeSentence("ferry trip"))
        XCTAssertFalse(SentenceRules.looksLikeSentence("\"boat trip in june\""))
    }

    func testRead() {
        let a = SentenceRules.read("the invoice from the harbour office last spring", now: now, calendar: cal)
        XCTAssertEqual(a.from, "harbour office"); XCTAssertEqual(a.words, "invoice"); XCTAssertEqual(a.timeWords, "last spring")
        XCTAssertEqual(a.after, d(2026, 3, 1)); XCTAssertEqual(a.before, d(2026, 6, 1)); XCTAssertFalse(a.hasAttachment)
        let b = SentenceRules.read("find the mail with a pdf from Anna Berg about the boat trip", now: now, calendar: cal)
        XCTAssertEqual(b.from, "Anna Berg"); XCTAssertTrue(b.hasAttachment); XCTAssertEqual(b.words, "boat trip"); XCTAssertNil(b.after)
        let c = SentenceRules.read("ferry times in March 2025", now: now, calendar: cal)
        XCTAssertNil(c.from); XCTAssertEqual(c.words, "ferry times"); XCTAssertEqual(c.after, d(2025, 3, 1)); XCTAssertEqual(c.before, d(2025, 4, 1))
    }

    func testMerge() {
        let s = "the invoice from the harbour office last spring"
        let rules = SentenceRules.read(s, now: now, calendar: cal)
        let good = SentenceRules.ModelAnswer(from: "harbour office", timeWords: "last spring", hasAttachment: true, words: "invoice")
        let m1 = SentenceRules.merge(good, with: rules, sentence: s, now: now, calendar: cal)
        XCTAssertEqual(m1.from, "harbour office"); XCTAssertEqual(m1.words, "invoice"); XCTAssertFalse(m1.hasAttachment)
        let bad = SentenceRules.ModelAnswer(from: "Anna Berg", timeWords: "last winter", hasAttachment: false, words: "invoice berth receipt")
        let m2 = SentenceRules.merge(bad, with: rules, sentence: s, now: now, calendar: cal)
        XCTAssertEqual(m2.from, "harbour office")          // invented sender dropped
        XCTAssertEqual(m2.after, d(2026, 3, 1))            // invented time dropped, rules' range stays
        XCTAssertEqual(m2.words, "invoice")                // invented words dropped
    }

    func testLine() {
        let p = SentencePlan(from: "harbour office", after: d(2026, 3, 1), before: d(2026, 6, 1), hasAttachment: true, words: "invoice")
        XCTAssertEqual(SentenceRules.line(for: p, calendar: cal), "Looking for: mail from harbour office · 1 Mar – 31 May 2026 · with a file · with the words “invoice”")
        XCTAssertEqual(SentenceRules.line(for: SentencePlan(words: "invoice ferry"), calendar: cal), "Looking for: with the words “invoice ferry”")
    }
}
