import Foundation

/// What a typed sentence means for the search: the search's own filters. (Sentence lane, 0.3.)
/// Dates follow SQLiteStore: `after` is INCLUSIVE (m.date >= after), `before` is EXCLUSIVE (m.date < before),
/// so a range is "start of the first day" … "start of the day after the last day".
public struct SentencePlan: Equatable, Sendable {
    public var from: String?
    public var after: Date?
    public var before: Date?
    public var hasAttachment: Bool
    public var words: String
    public var timeWords: String?
    public init(from: String? = nil, after: Date? = nil, before: Date? = nil, hasAttachment: Bool = false, words: String = "", timeWords: String? = nil) {
        self.from = from; self.after = after; self.before = before; self.hasAttachment = hasAttachment; self.words = words; self.timeWords = timeWords
    }
}

/// English time phrases → whole days.
public enum TimePhrases {
    public static func range(for phrase: String, now: Date, calendar: Calendar) -> (after: Date, before: Date)? {
        var w = tokens(phrase)
        while let f = w.first, ["in", "during", "the", "of"].contains(f), w.count > 1 { w.removeFirst() }
        guard !w.isEmpty else { return nil }
        let cal = calendar
        let today = cal.startOfDay(for: now)
        func addDays(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: d) ?? d }
        func interval(_ c: Calendar.Component, _ offset: Int) -> (Date, Date)? {
            guard let d = cal.date(byAdding: c, value: offset, to: now), let i = cal.dateInterval(of: c, for: d) else { return nil }
            return (i.start, i.end)
        }
        func dayStart(_ y: Int, _ m: Int) -> Date? { cal.date(from: DateComponents(year: y, month: m, day: 1)) }
        let nowYear = cal.component(.year, from: now)
        let joined = w.joined(separator: " ")
        switch joined {
        case "today": return (today, addDays(today, 1))
        case "yesterday": return (addDays(today, -1), today)
        case "this week": return interval(.weekOfYear, 0).map { ($0.0, $0.1) }
        case "last week": return interval(.weekOfYear, -1).map { ($0.0, $0.1) }
        case "this month": return interval(.month, 0).map { ($0.0, $0.1) }
        case "last month": return interval(.month, -1).map { ($0.0, $0.1) }
        case "this year": return interval(.year, 0).map { ($0.0, $0.1) }
        case "last year": return interval(.year, -1).map { ($0.0, $0.1) }
        default: break
        }
        // "last 3 days", "past two weeks", "last 6 months"
        if w.count == 3, ["last", "past"].contains(w[0]), let n = number(w[1]), n > 0 {
            let unit = w[2].hasSuffix("s") ? String(w[2].dropLast()) : w[2]
            let start: Date?
            switch unit {
            case "day": start = addDays(today, -n)
            case "week": start = addDays(today, -7 * n)
            case "month": start = cal.date(byAdding: .month, value: -n, to: today)
            default: start = nil
            }
            if let s = start { return (s, addDays(today, 1)) }
            return nil
        }
        // "two years ago": that whole calendar year
        if w.count == 3, let n = number(w[0]), n > 0, w[1] == "years" || w[1] == "year", w[2] == "ago" {
            guard let s = dayStart(nowYear - n, 1), let e = dayStart(nowYear - n + 1, 1) else { return nil }
            return (s, e)
        }
        // a month name, a season, a bare year — with an optional "last"/"this" and an optional year
        var rest = w
        let saidLast = rest.first == "last"
        if let f = rest.first, ["last", "this"].contains(f) { rest.removeFirst() }
        guard let head = rest.first else { return nil }
        let year: Int? = rest.count == 2 ? yearNumber(rest[1]) : nil
        if rest.count == 1, let y = yearNumber(head), w.count == 1 || w[0] == "in" { guard let s = dayStart(y, 1), let e = dayStart(y + 1, 1) else { return nil }; return (s, e) }
        guard rest.count == 1 || year != nil else { return nil }
        if let m = months[head] {
            if head == "may", year == nil, w.count == 1 { return nil }   // "may" alone is a verb
            var y = year ?? nowYear
            if year == nil, let s = dayStart(y, m), s > now { y -= 1 }
            // "last March" said in March means the March before this one.
            if year == nil, saidLast, let s = dayStart(y, m), let e = cal.date(byAdding: .month, value: 1, to: s), s <= now, now < e { y -= 1 }
            guard let s = dayStart(y, m), let e = cal.date(byAdding: .month, value: 1, to: s) else { return nil }
            return (s, e)
        }
        if let startMonth = seasons[head] {
            var y = year ?? nowYear
            if year == nil, let s = dayStart(y, startMonth), s > now { y -= 1 }
            // "last winter" said in winter means the winter before this one.
            if year == nil, saidLast, let s = dayStart(y, startMonth), let e = cal.date(byAdding: .month, value: 3, to: s), s <= now, now < e { y -= 1 }
            guard let s = dayStart(y, startMonth), let e = cal.date(byAdding: .month, value: 3, to: s) else { return nil }
            return (s, e)
        }
        return nil
    }

    /// The first (longest) run of words that is a time phrase: word positions + the days.
    static func find(in words: [String], now: Date, calendar: Calendar) -> (indices: Range<Int>, range: (after: Date, before: Date))? {
        for i in words.indices {
            for len in stride(from: min(5, words.count - i), through: 1, by: -1) {
                let span = words[i..<(i + len)].joined(separator: " ")
                if let r = range(for: span, now: now, calendar: calendar) { return (i..<(i + len), r) }
            }
        }
        return nil
    }

    static func tokens(_ s: String) -> [String] {
        s.lowercased().split(whereSeparator: { $0.isWhitespace }).map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty }
    }
    private static let months: [String: Int] = [
        "january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6, "july": 7, "august": 8, "september": 9, "october": 10, "november": 11, "december": 12,
        "jan": 1, "feb": 2, "apr": 4, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "sept": 9, "oct": 10, "nov": 11, "dec": 12]
    private static let seasons: [String: Int] = ["spring": 3, "summer": 6, "autumn": 9, "fall": 9, "winter": 12]
    private static let numberWords = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12]
    private static func number(_ s: String) -> Int? { Int(s) ?? numberWords[s] }
    private static func yearNumber(_ s: String) -> Int? { s.count == 4 ? Int(s).flatMap { (1900...2100).contains($0) ? $0 : nil } : nil }
}

public enum SentenceRules {
    /// What the model hands back: plain strings, nothing decided.
    public struct ModelAnswer: Sendable {
        public var from: String, timeWords: String, hasAttachment: Bool, words: String
        public init(from: String, timeWords: String, hasAttachment: Bool, words: String) {
            self.from = from; self.timeWords = timeWords; self.hasAttachment = hasAttachment; self.words = words
        }
    }

    private static let keys = ["from", "has", "after", "before", "in"]
    private static let filler: Set<String> = ["the", "a", "an", "mail", "mails", "email", "emails", "message", "messages", "that", "which", "about", "find", "show", "me", "i", "got",
        "sent", "with", "was", "is", "of", "in", "where", "my", "from", "to", "for", "and", "please", "had", "have", "it", "this", "last", "ago", "received", "came", "get",
        "those", "all", "any", "something", "there", "on", "at", "by", "looking", "look", "search", "were", "are", "one", "some"]
    private static let nameStops: Set<String> = ["in", "on", "about", "with", "that", "which", "where", "for", "and", "containing", "regarding", "sent", "dated", "during", "since",
        "the", "a", "an", "has", "having", "attached", "to", "at", "by", "when", "was", "is", "mail", "email", "message"]
    private static let fileWords: Set<String> = ["attachment", "attachments", "attached", "file", "files", "pdf", "pdfs", "document", "documents", "photo", "photos", "picture", "pictures"]

    public static func looksLikeSentence(_ typed: String) -> Bool {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = t.split(whereSeparator: { $0.isWhitespace })
        guard parts.count >= 3 else { return false }
        if t.hasPrefix("\"") && t.hasSuffix("\"") && t.filter({ $0 == "\"" }).count == 2 { return false }
        for p in parts {
            if let c = p.firstIndex(of: ":"), keys.contains(p[..<c].lowercased()) { return false }
        }
        return true
    }

    public static func read(_ sentence: String, now: Date, calendar: Calendar = .current) -> SentencePlan {
        let words = sentence.split(whereSeparator: { $0.isWhitespace }).map { String($0).trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty }
        let lower = words.map { $0.lowercased() }
        var used = Set<Int>()
        var plan = SentencePlan()
        if let t = TimePhrases.find(in: lower, now: now, calendar: calendar) {
            plan.after = t.range.after; plan.before = t.range.before
            plan.timeWords = words[t.indices].joined(separator: " ")
            used.formUnion(t.indices)
        }
        for (i, w) in lower.enumerated() where fileWords.contains(w) && !used.contains(i) { plan.hasAttachment = true; used.insert(i) }
        if let f = lower.firstIndex(of: "from"), !used.contains(f) {
            var j = f + 1, name: [String] = []
            while j < words.count, !used.contains(j), name.count < 3 {
                if nameStops.contains(lower[j]) { if name.isEmpty && ["the", "a", "an", "my"].contains(lower[j]) { j += 1; continue }; break }
                name.append(words[j]); j += 1
            }
            used.insert(f)
            if !name.isEmpty { plan.from = name.joined(separator: " "); for k in (f + 1)..<j { used.insert(k) } }
        }
        let rest = words.indices.filter { !used.contains($0) && !filler.contains(lower[$0]) }.map { words[$0] }
        plan.words = rest.prefix(4).joined(separator: " ")
        return plan
    }

    public static func merge(_ answer: ModelAnswer, with rules: SentencePlan, sentence: String, now: Date, calendar: Calendar = .current) -> SentencePlan {
        let text = sentence.lowercased()
        func grounded(_ s: String) -> Bool {
            let ws = s.lowercased().split(whereSeparator: { $0.isWhitespace }).map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty }
            return !ws.isEmpty && ws.allSatisfy { text.contains($0) }
        }
        var plan = rules
        let f = answer.from.trimmingCharacters(in: .whitespaces)
        if !f.isEmpty, grounded(f) { plan.from = f }
        let t = answer.timeWords.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty, grounded(t), let r = TimePhrases.range(for: t, now: now, calendar: calendar) {
            plan.after = r.after; plan.before = r.before; plan.timeWords = t
        }
        let ws = answer.words.split(whereSeparator: { $0.isWhitespace }).map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty && grounded($0) }
        if !ws.isEmpty { plan.words = ws.prefix(4).joined(separator: " ") }
        plan.hasAttachment = rules.hasAttachment
        return plan
    }

    public static func line(for plan: SentencePlan, calendar: Calendar = .current) -> String {
        var parts: [String] = []
        if let f = plan.from { parts.append("mail from \(f)") }
        if let a = plan.after, let b = plan.before {
            let last = calendar.date(byAdding: .day, value: -1, to: b) ?? b
            let sameDay = calendar.isDate(a, inSameDayAs: last)
            let sameYear = calendar.component(.year, from: a) == calendar.component(.year, from: last)
            if sameDay { parts.append(day(a, calendar, year: true)) }
            else if sameYear { parts.append("\(day(a, calendar, year: false)) – \(day(last, calendar, year: true))") }
            else { parts.append("\(day(a, calendar, year: true)) – \(day(last, calendar, year: true))") }
        } else if let a = plan.after { parts.append("since " + day(a, calendar, year: true)) }
        else if let b = plan.before { parts.append("before " + day(b, calendar, year: true)) }
        if plan.hasAttachment { parts.append("with a file") }
        if !plan.words.isEmpty { parts.append("with the words “\(plan.words)”") }
        return parts.isEmpty ? "Looking for: nothing to filter" : "Looking for: " + parts.joined(separator: " · ")
    }

    private static func day(_ d: Date, _ cal: Calendar, year: Bool) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = cal; f.timeZone = cal.timeZone
        f.dateFormat = year ? "d MMM yyyy" : "d MMM"
        return f.string(from: d)
    }
}
