import Foundation

public enum ParagonLink {
    public static let scheme = "amsmailcompanion"
    /// The link that opens one mail in this app: amsmailcompanion://m?id=<Message-ID, encoded>
    public static func mailLink(messageID: String) -> URL {
        var c = URLComponents(); c.scheme = scheme; c.host = "m"
        c.queryItems = [URLQueryItem(name: "id", value: messageID)]
        return c.url ?? URL(string: scheme + "://m")!
    }
    /// 0.23 Copy link: the words put on the clipboard for one mail — the same link a PARAGON task gets, so AMS File Mate
    /// (its "A mail" button) and any other app can open the mail again. Nil when the mail has no Message-ID (nothing to find it by).
    public static func copyText(for message: MailMessage) -> String? {
        let id = message.messageID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { return nil }
        // Review 0.23: "+" written as %2B, as in the PARAGON task, so no app can read it as a space.
        return mailLink(messageID: id).absoluteString.replacingOccurrences(of: "+", with: "%2B")
    }
    public static func messageID(from url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme, url.host == "m" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value
    }
    /// The PARAGON capture link: a task in PARAGON's Inbox whose words end with a link back to the mail.
    /// PARAGON takes `amspara://capture?text=…` and opens `[words](other-app:address)` links in a note.
    /// 0.20: the line reads `Subject — from Name [Open the mail](…)`, the same as PARAGON's own
    /// Send Mail line; before it was `Subject [Mail from Name: Subject](…)`, the subject twice.
    public static func captureLink(for message: MailMessage) -> URL {
        let subject = plain(message.subject).isEmpty ? "Mail with no subject" : plain(message.subject)
        return captureLink(for: message, words: "\(subject) — from \(plain(message.from.display))")
    }

    /// Square brackets would end the link early in PARAGON: they become round ones.
    /// 0.21: a mail's subject and name come from its sender, so nothing in them may act as PARAGON's own marks: ">2026-01-01"
    /// (a due date), "#tag", "@done(…)" and other "@" words, "!" alone (priority), "~2h" (time), "^t1a2b" (a task id). Those signs
    /// become look-alike letters, so the words read the same but PARAGON takes them as words. One line only.
    static func plain(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
            .replacingOccurrences(of: ">", with: "›").replacingOccurrences(of: "#", with: "＃")
            .replacingOccurrences(of: "@", with: "＠").replacingOccurrences(of: "~", with: "∼").replacingOccurrences(of: "^", with: "ˆ")
        t = String(t.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) || CharacterSet.newlines.contains($0) ? " " : Character($0) })
        t = t.split(separator: " ", omittingEmptySubsequences: true).map { w in
            w.allSatisfy({ $0 == "!" }) ? String(repeating: "ǃ", count: w.count) : String(w)
        }.joined(separator: " ")
        while t.hasPrefix("!") { t.removeFirst() }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Add to calendar (0.7.1): a task "Prepare: <event>" due on a day — PARAGON reads `>2026-12-03` in the
    /// words as the task's date (its TaskParser `dueRegex`), so the date travels inside the words.
    public static func prepareLink(for message: MailMessage, event: String, due: Date, calendar: Calendar = .current) -> URL {
        let d = calendar.dateComponents([.year, .month, .day], from: due)
        let day = String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
        return captureLink(for: message, words: "Prepare: \(plain(event)) >\(day)")   // plain(): a ">" in the name never reads as a date
    }

    /// The day a "Prepare" task is due: the day before the event, or the event's own day.
    public static func prepareDay(eventStart: Date, dayBefore: Bool, calendar: Calendar = .current) -> Date {
        let day = calendar.startOfDay(for: eventStart)
        return dayBefore ? (calendar.date(byAdding: .day, value: -1, to: day) ?? day) : day
    }

    static func captureLink(for message: MailMessage, words: String) -> URL {
        let back = mailLink(messageID: message.messageID).absoluteString
            .replacingOccurrences(of: "(", with: "%28").replacingOccurrences(of: ")", with: "%29")
        var c = URLComponents(); c.scheme = "amspara"; c.host = "capture"
        c.queryItems = [URLQueryItem(name: "text", value: "\(words) [Open the mail](\(back))"),
                        URLQueryItem(name: "target", value: "inbox")]
        // 0.21: "+" is left as it is by URLComponents, and PARAGON may read it as a space.
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return c.url!
    }
}

