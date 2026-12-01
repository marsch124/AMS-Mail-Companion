import Foundation

/// 0.8: the rules of the mail list — sort by, both inboxes in one list, search in, and what a choice of several acts on.
public enum ListRules {
    /// The folder id of "All Inboxes" (iCloud and Gmail in one list). Not a real folder: no server has it.
    public static let allInboxesID = "all-inboxes"

    /// The conversations in the chosen order. Ties keep the newest first, so the order never jumps on a redraw.
    public static func sorted(_ list: [Conversation], by sort: ListSort) -> [Conversation] {
        func newest(_ c: Conversation) -> Date { c.newest?.date ?? .distantPast }
        func sender(_ c: Conversation) -> String { c.newest.map { $0.from.name.isEmpty ? $0.from.address : $0.from.name } ?? "" }
        func subject(_ c: Conversation) -> String {
            // "Re: Fwd: Plans" sorts under P.
            var s = c.subject.trimmingCharacters(in: .whitespaces)
            while let r = s.range(of: #"^(re|fwd?|sv|vs|aw|wg)\s*:\s*"#, options: [.regularExpression, .caseInsensitive]) { s.removeSubrange(r) }
            return s
        }
        let byDate = list.sorted { newest($0) == newest($1) ? $0.id < $1.id : newest($0) > newest($1) }
        func words(_ a: String, _ b: String) -> ComparisonResult { a.localizedStandardCompare(b) }
        switch sort {
        case .newest: return byDate
        case .oldest: return byDate.reversed()
        case .sender: return stable(byDate) { words(sender($0), sender($1)) }
        case .subject: return stable(byDate) { words(subject($0), subject($1)) }
        case .unreadFirst: return stable(byDate) { a, b in a.hasUnread == b.hasUnread ? .orderedSame : (a.hasUnread ? .orderedAscending : .orderedDescending) }
        }
    }

    private static func stable(_ list: [Conversation], _ compare: (Conversation, Conversation) -> ComparisonResult) -> [Conversation] {
        list.enumerated().sorted { x, y in
            let r = compare(x.element, y.element)
            return r == .orderedSame ? x.offset < y.offset : r == .orderedAscending
        }.map(\.element)
    }

    /// "All Inboxes": the mails of every Inbox in one list, newest first.
    public static func merged(_ inboxes: [[MailMessage]]) -> [MailMessage] {
        inboxes.flatMap { $0 }.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date > $1.date }
    }

    /// The start of an FTS5 column filter for "Search in" ("" for Everything; the caller closes the bracket).
    public static func columnFilter(_ field: SearchField) -> String {
        switch field {
        case .all: ""
        case .subject: "{subject} : ("
        case .from: "{fromName fromAddress} : ("
        case .to: "{recipients} : ("
        }
    }

    /// The text the words are looked for in (the device copy without the search index uses it too).
    public static func searchedText(_ m: MailMessage, body: String?, field: SearchField) -> String {
        func people(_ p: [Person]) -> String { p.map { $0.name + " " + $0.address }.joined(separator: " ") }
        switch field {
        case .all: return [m.subject, m.from.name, m.from.address, people(m.to + m.cc), m.preview, body ?? ""].joined(separator: " ")
        case .subject: return m.subject
        case .from: return m.from.name + " " + m.from.address
        case .to: return people(m.to + m.cc)
        }
    }

    /// The grey words in the empty search field: "Search subjects in Inbox".
    public static func placeholder(field: SearchField, folderName: String?) -> String {
        let what: String
        switch field {
        case .all: what = "Search all mail"
        case .subject: what = "Search subjects"
        case .from: what = "Search senders"
        case .to: what = "Search who it went to"
        }
        guard let folderName else { return field == .all ? what : what + " in all folders" }
        return (field == .all ? "Search" : what) + " in " + folderName
    }

    /// Mails chosen together, grouped so each group can move with one server step: same account, same folder.
    public static func moveGroups(_ messages: [MailMessage]) -> [[MailMessage]] {
        var order: [String] = [], groups: [String: [MailMessage]] = [:]
        for m in messages {
            if groups[m.folderID] == nil { order.append(m.folderID) }
            groups[m.folderID, default: []].append(m)
        }
        return order.map { groups[$0]! }
    }
}
