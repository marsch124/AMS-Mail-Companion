import Foundation

public extension SearchQuery {
    /// "from:anna ferry has:attachment after:2026-01-31 before:2026-03-01 "boat trip"" → a query.
    /// `in:` is read by `folderWords(in:)` (the screen finds the folder and sets `folderID`).
    static func parse(_ typed: String, now: Date = Date()) -> SearchQuery {
        var q = SearchQuery()
        var plain: [String] = []
        for t in tokens(typed) {
            if t.isQuoted { plain.append("\"" + t.value + "\""); continue }
            guard let (key, value) = t.keyValue else { plain.append(t.value); continue }
            switch key {
            case "from": q.from = value
            case "has" where ["attachment", "attachments", "file", "files"].contains(value.lowercased()): q.hasAttachment = true
            case "after": if let d = day(value) { q.after = d } else { plain.append(t.raw) }
            case "before": if let d = day(value) { q.before = d } else { plain.append(t.raw) }
            case "in": break
            default: plain.append(t.raw)
            }
        }
        q.words = plain.joined(separator: " ")
        return q
    }

    /// The words the server is asked for: each word on its own (all must be there), a "quoted phrase" kept whole.
    static func serverTerms(_ words: String) -> [String] {
        var out: [String] = [], cur = "", inQuote = false
        func flush() { let t = cur.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { out.append(t) }; cur = "" }
        for ch in words {
            if ch == "\"" || ch == "\u{201C}" || ch == "\u{201D}" { flush(); inQuote.toggle() }
            else if ch.isWhitespace && !inQuote { flush() }
            else { cur.append(ch) }
        }
        flush()
        return out
    }

    /// The folders the server is asked in. Gmail: its "All Mail" holds everything. Others: every folder but Junk and Trash.
    /// A chosen folder (or "This folder") narrows it to those.
    static func serverFolders(all: [MailFolder], only: Set<String>?) -> [MailFolder] {
        if let only { return all.filter { only.contains($0.id) } }
        var out: [MailFolder] = []
        for account in Dictionary(grouping: all, by: \.accountID).sorted(by: { $0.key < $1.key }) {
            let fs = account.value
            if let allMail = fs.first(where: { $0.role == .archive && $0.path.hasPrefix("[") }) { out.append(allMail); continue }
            out += fs.filter { $0.role != .junk && $0.role != .trash && $0.role != .drafts }
        }
        return out
    }

    /// Whether a hit may be kept on this Mac right away. A folder the checks have never read is fine (its first check loads
    /// the newest window anyway, see Syncer). In a folder they know, a mail newer than the newest known would make the
    /// checks skip the mail in between: it is brought in by a check first.
    static func keepsHit(uid: UInt32, folderTop: UInt32?, folderKnown: Bool) -> Bool {
        guard folderKnown, let top = folderTop else { return true }
        return uid <= top
    }

    /// The folder words after `in:` ("in:travel" or `in:"book club"`), or nil.
    static func folderWords(in typed: String) -> String? {
        for t in tokens(typed) where !t.isQuoted {
            if let (key, value) = t.keyValue, key == "in" { return value }
        }
        return nil
    }

    private struct Token {
        var raw: String          // as typed
        var value: String        // for a plain token the word; for key:value the whole; for quoted the phrase
        var isQuoted: Bool
        var keyValue: (String, String)?
    }

    private static func tokens(_ s: String) -> [Token] {
        var out: [Token] = []
        var cur = "", inQuote = false, quoteWasWhole = false, hadQuote = false
        func flush() {
            defer { cur = ""; inQuote = false; hadQuote = false; quoteWasWhole = false }
            guard !cur.isEmpty else { return }
            if hadQuote && quoteWasWhole {
                let phrase = cur.replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespaces)
                if !phrase.isEmpty { out.append(Token(raw: cur, value: phrase, isQuoted: true, keyValue: nil)) }
                return
            }
            if let colon = cur.firstIndex(of: ":") {
                let key = cur[..<colon].lowercased()
                let value = cur[cur.index(after: colon)...].replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespaces)
                if !value.isEmpty, key.allSatisfy({ $0.isLetter }), ["from", "has", "after", "before", "in"].contains(key) {
                    out.append(Token(raw: cur, value: cur, isQuoted: false, keyValue: (key, value))); return
                }
            }
            out.append(Token(raw: cur, value: cur.replacingOccurrences(of: "\"", with: ""), isQuoted: false, keyValue: nil))
        }
        for ch in s {
            if ch == "\"" {
                if !inQuote && cur.isEmpty { quoteWasWhole = true }
                inQuote.toggle(); hadQuote = true; cur.append(ch)
            } else if ch.isWhitespace && !inQuote { flush() }
            else { cur.append(ch) }
        }
        flush()
        return out
    }

    private static func day(_ s: String) -> Date? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, s.split(separator: "-").count == 3 else { return nil }
        var c = DateComponents(); c.year = p[0]; c.month = p[1]; c.day = p[2]
        let cal = Calendar(identifier: .gregorian)
        guard let d = cal.date(from: c), cal.dateComponents([.year, .month, .day], from: d) == c.withOnlyYMD else { return nil }
        return d
    }
}

private extension DateComponents {
    var withOnlyYMD: DateComponents { var c = DateComponents(); c.year = year; c.month = month; c.day = day; return c }
}
