import Foundation

/// The rules of the menu bar envelope (0.6): which mails, how grouped, what it shows and says.
public enum MenuBarRules {
    public struct SenderGroup: Hashable, Sendable, Identifiable {
        public var id: String
        public var person: Person
        public var messages: [MailMessage]
        public var unread: Int { messages.filter { !$0.isRead }.count }
        public var newest: Date { messages.map(\.date).max() ?? .distantPast }
        public init(id: String, person: Person, messages: [MailMessage]) {
            self.id = id; self.person = person; self.messages = messages
        }
    }

    /// Newest first across all Inboxes, the same mail (messageID) once, at most `limit` (clamped 5…100).
    public static func newest(_ inboxMail: [MailMessage], limit: Int) -> [MailMessage] {
        let cap = min(max(limit, 5), 100)
        var seen = Set<String>()
        var out: [MailMessage] = []
        for m in inboxMail.sorted(by: { $0.date > $1.date }) {
            if !m.messageID.isEmpty, !seen.insert(m.messageID).inserted { continue }
            out.append(m)
            if out.count == cap { break }
        }
        return out
    }

    /// Grouped by sender; groups ordered by their newest mail; mails inside newest first.
    public static func groups(_ messages: [MailMessage]) -> [SenderGroup] {
        var order: [String] = []
        var byID: [String: [MailMessage]] = [:]
        for m in messages.sorted(by: { $0.date > $1.date }) {
            let addr = m.from.address.lowercased()
            let key = addr.isEmpty ? m.from.name : addr
            if byID[key] == nil { order.append(key) }
            byID[key, default: []].append(m)
        }
        return order.map { key in
            let list = byID[key] ?? []
            return SenderGroup(id: key, person: list[0].from, messages: list)
        }
    }

    public enum Icon: Equatable, Sendable { case quiet, new(Int), problem }

    public static func icon(unread: Int, problem: String?) -> Icon {
        if let p = problem, !p.isEmpty { return .problem }
        return unread > 0 ? .new(unread) : .quiet
    }

    public static func markText(unread: Int, mark: MenuBarMark) -> String? {
        guard mark == .number, unread > 0 else { return nil }
        return unread > 99 ? "99+" : String(unread)
    }

    public static func when(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "HH:mm"
        let time = f.string(from: date)
        if calendar.isDate(date, inSameDayAs: now) { return time }
        if let y = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: y) {
            return "yesterday " + time
        }
        f.dateFormat = "d MMM HH:mm"
        return f.string(from: date)
    }

    public static func hover(unread: Int, newestUnread: Date?, checked: Date?, problem: String?,
                             now: Date, calendar: Calendar = .current) -> String {
        let hasProblem = (problem?.isEmpty == false)
        let line1: String
        if hasProblem, let p = problem {
            line1 = p
        } else if unread > 0 {
            let noun = unread == 1 ? "1 mail not read" : "\(unread) mails not read"   // 0.21: counts say "not read"
            if let n = newestUnread { line1 = "\(noun), newest at " + when(n, now: now, calendar: calendar) }
            else { line1 = noun }
        } else {
            line1 = "Everything is read"
        }
        let line2: String
        if let c = checked {
            line2 = (hasProblem ? "Last checked: " : "Checked ") + when(c, now: now, calendar: calendar)
        } else {
            line2 = "Not checked yet"
        }
        return line1 + "\n" + line2
    }

    public enum IconMenuEntry: String, CaseIterable, Sendable {
        case checkNow, openApp, goThrough, settings, separator, quit
        public var title: String {
            switch self {
            case .checkNow: return "Check for mail now"
            case .openApp: return "Open AMS Mail Companion"
            case .goThrough: return "Go through the Inbox"
            case .settings: return "Settings…"
            case .separator: return ""
            case .quit: return "Quit AMS Mail Companion"
            }
        }
    }
}
