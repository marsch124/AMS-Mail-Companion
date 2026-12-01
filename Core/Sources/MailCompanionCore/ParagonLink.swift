import Foundation

public enum ParagonLink {
    public static let scheme = "amsmailcompanion"
    /// The link that opens one mail in this app: amsmailcompanion://m?id=<Message-ID, encoded>
    public static func mailLink(messageID: String) -> URL {
        var c = URLComponents(); c.scheme = scheme; c.host = "m"
        c.queryItems = [URLQueryItem(name: "id", value: messageID)]
        return c.url ?? URL(string: scheme + "://m")!
    }
    public static func messageID(from url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme, url.host == "m" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value
    }
    /// The PARAGON capture link: a task in PARAGON's Inbox whose words end with a link back to the mail.
    /// PARAGON takes `amspara://capture?text=…` and opens `[words](other-app:address)` links in a note.
    public static func captureLink(for message: MailMessage) -> URL { captureLink(for: message, words: message.subject) }

    /// Add to calendar (0.7.1): a task "Prepare: <event>" due on a day — PARAGON reads `>2026-12-03` in the
    /// words as the task's date (its TaskParser `dueRegex`), so the date travels inside the words.
    public static func prepareLink(for message: MailMessage, event: String, due: Date, calendar: Calendar = .current) -> URL {
        let d = calendar.dateComponents([.year, .month, .day], from: due)
        let day = String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
        let name = event.replacingOccurrences(of: ">", with: "›")   // a ">" in the name must not read as a date
        return captureLink(for: message, words: "Prepare: \(name) >\(day)")
    }

    /// The day a "Prepare" task is due: the day before the event, or the event's own day.
    public static func prepareDay(eventStart: Date, dayBefore: Bool, calendar: Calendar = .current) -> Date {
        let day = calendar.startOfDay(for: eventStart)
        return dayBefore ? (calendar.date(byAdding: .day, value: -1, to: day) ?? day) : day
    }

    static func captureLink(for message: MailMessage, words: String) -> URL {
        let safeSubject = message.subject.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
        let back = mailLink(messageID: message.messageID).absoluteString
            .replacingOccurrences(of: "(", with: "%28").replacingOccurrences(of: ")", with: "%29")
        var c = URLComponents(); c.scheme = "amspara"; c.host = "capture"
        c.queryItems = [URLQueryItem(name: "text", value: "\(words) [Mail from \(message.from.display): \(safeSubject)](\(back))"),
                        URLQueryItem(name: "target", value: "inbox")]
        return c.url!
    }
}

