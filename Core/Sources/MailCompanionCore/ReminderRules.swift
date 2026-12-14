import Foundation

/// The times offered by "Snooze" and "Remind me if no reply" (0.17). Pure rules: the clock and the calendar are passed in.
public enum WhenRules {
    public struct Choice: Identifiable, Hashable, Sendable {
        public var id: String { title }
        public var title: String
        public var date: Date
    }

    /// Snooze: in 3 hours · this evening (before 17:00) · tomorrow 08:00 · this weekend (Sat 09:00, on weekdays) · next week (Mon 08:00).
    public static func snoozeChoices(now: Date, calendar cal: Calendar = .current) -> [Choice] {
        var out: [Choice] = [Choice(title: "In 3 hours", date: now.addingTimeInterval(3 * 3600))]
        func at(_ h: Int, on day: Date) -> Date { cal.date(bySettingHour: h, minute: 0, second: 0, of: day) ?? day }
        if cal.component(.hour, from: now) < 17 { out.append(Choice(title: "This evening", date: at(18, on: now))) }
        if let t = cal.date(byAdding: .day, value: 1, to: now) { out.append(Choice(title: "Tomorrow morning", date: at(8, on: t))) }
        let weekday = cal.component(.weekday, from: now)          // 1 = Sunday … 7 = Saturday
        if (2...6).contains(weekday), let sat = cal.nextDate(after: now, matching: DateComponents(hour: 9, weekday: 7), matchingPolicy: .nextTime) {
            out.append(Choice(title: "This weekend", date: sat))
        }
        if let mon = cal.nextDate(after: now, matching: DateComponents(hour: 8, weekday: 2), matchingPolicy: .nextTime) {
            out.append(Choice(title: "Next week", date: mon))
        }
        return out.sorted { $0.date < $1.date }
    }

    /// Remind me if no reply: in 1 day · 3 days · 1 week · 2 weeks, always at 08:00.
    public static func replyChoices(now: Date, calendar cal: Calendar = .current) -> [Choice] {
        [(1, "In 1 day"), (3, "In 3 days"), (7, "In 1 week"), (14, "In 2 weeks")].compactMap { days, title in
            guard let d = cal.date(byAdding: .day, value: days, to: now) else { return nil }
            return Choice(title: title, date: cal.date(bySettingHour: 8, minute: 0, second: 0, of: d) ?? d)
        }
    }

    /// "tomorrow 08:00", "Sat 5 Dec 09:00" — the time in words for lines and buttons.
    public static func words(_ date: Date, now: Date, calendar cal: Calendar = .current) -> String {
        let f = DateFormatter(); f.calendar = cal; f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "HH:mm"; let time = f.string(from: date)
        if cal.isDate(date, inSameDayAs: now) { return "today \(time)" }
        if let t = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(date, inSameDayAs: t) { return "tomorrow \(time)" }
        f.dateFormat = "EEE d MMM HH:mm"; return f.string(from: date)
    }
}

public enum SnoozeRules {
    /// The list without the conversations that are asleep (a search still finds them).
    /// 0.21: a conversation where someone else wrote after it was snoozed is awake again (`own` = my addresses).
    public static func hiding(_ list: [Conversation], snoozed: [SnoozeEntry], now: Date, own: [String] = []) -> [Conversation] {
        let asleep = Dictionary(snoozed.filter { $0.until > now }.map { ($0.threadKey, $0) }, uniquingKeysWith: { a, _ in a })
        return asleep.isEmpty ? list : list.filter { c in asleep[c.id].map { replyCame($0, in: c, own: own) } ?? true }
    }
    /// True when a mail from someone else (not one of `own`) arrived after the snooze was set.
    /// 0.21 review (L3): with the marks of the mails seen at snooze time, only a NEW mail counts (its date is not trusted).
    public static func replyCame(_ e: SnoozeEntry, in c: Conversation?, own: [String]) -> Bool {
        guard let c else { return false }
        let mine = Set(own.map { $0.lowercased() })
        if let seen = e.seen {
            let known = Set(seen)
            return c.messages.contains { !known.contains(StableHash.hex($0.messageID)) && !mine.contains($0.from.address.lowercased()) }
        }
        guard let set = e.setAt else { return false }
        return c.messages.contains { $0.date > set && !mine.contains($0.from.address.lowercased()) }
    }
    /// The marks of a conversation's mails, kept with a new snooze.
    public static func seen(_ c: Conversation) -> [String] { Array(Set(c.messages.map { StableHash.hex($0.messageID) })).sorted() }
    public static func adding(_ entry: SnoozeEntry, to list: [SnoozeEntry]) -> [SnoozeEntry] {
        list.filter { $0.threadKey != entry.threadKey } + [entry]
    }
    public static func removing(_ key: String, from list: [SnoozeEntry]) -> [SnoozeEntry] { list.filter { $0.threadKey != key } }
    /// Split at `now`: the ones whose time has come are back, the rest keep sleeping.
    public static func due(_ list: [SnoozeEntry], now: Date) -> (back: [SnoozeEntry], keep: [SnoozeEntry]) {
        (list.filter { $0.until <= now }, list.filter { $0.until > now })
    }
}

public enum ReminderRules {
    public enum State: Equatable, Sendable { case waiting, overdue, answered }

    /// Answered = a mail from someone else (not one of my own addresses) newer than my mail.
    public static func answered(_ r: ReplyReminder, in c: Conversation?, own: [String]) -> Bool {
        guard let c else { return false }
        let mine = Set(own.map { $0.lowercased() })
        return c.messages.contains { $0.date > r.sentDate && !mine.contains($0.from.address.lowercased()) }
    }
    public static func state(_ r: ReplyReminder, in c: Conversation?, own: [String], now: Date) -> State {
        if answered(r, in: c, own: own) { return .answered }
        return r.due <= now ? .overdue : .waiting
    }
    public static func adding(_ r: ReplyReminder, to list: [ReplyReminder]) -> [ReplyReminder] { list.filter { $0.threadKey != r.threadKey } + [r] }
    public static func removing(_ key: String, from list: [ReplyReminder]) -> [ReplyReminder] { list.filter { $0.threadKey != key } }
    /// The words of one waiting line: "No reply yet — since Mon 30 Nov 08:00" or "Waiting — asks again tomorrow 08:00".
    public static func line(_ r: ReplyReminder, state: State, now: Date, calendar: Calendar = .current) -> String {
        switch state {
        case .answered: return "Answered"
        case .overdue: return "No reply yet — asked again " + WhenRules.words(r.due, now: now, calendar: calendar)
        case .waiting: return "Waiting — asks again " + WhenRules.words(r.due, now: now, calendar: calendar)
        }
    }
}
