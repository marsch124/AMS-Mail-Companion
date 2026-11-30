import Foundation

// The rules, in their FIRST simple form. The logic lane makes each one good and tests it;
// the names and signatures stay, because the screens call them.

public enum Threading {
    /// The subject without "Re:", "Fwd:", "Sv:", "Vs:" … in lower case.
    public static func rootSubject(_ subject: String) -> String {
        var s = subject.trimmingCharacters(in: .whitespaces)
        let prefixes = ["re:", "fwd:", "fw:", "sv:", "vs:", "aw:", "wg:"]
        var changed = true
        while changed {
            changed = false
            for p in prefixes where s.lowercased().hasPrefix(p) {
                s = String(s.dropFirst(p.count)).trimmingCharacters(in: .whitespaces); changed = true
            }
        }
        return s.lowercased()
    }
    /// Gives every mail its threadID. `known` maps a Message-ID to the threadID it already has.
    public static func assign(_ messages: [MailMessage], known: [String: String] = [:]) -> [MailMessage] {
        var known = known
        return messages.sorted { $0.date < $1.date }.map { m in
            var m = m
            let linked = ([m.inReplyTo].compactMap { $0 } + m.references).compactMap { known[$0] }.first
            m.threadID = known[m.messageID] ?? linked ?? ("t:" + m.messageID)
            known[m.messageID] = m.threadID
            return m
        }
    }
}

public enum QuoteFolder {
    public struct Parts: Hashable, Sendable { public var fresh: String; public var quoted: String? }
    /// Splits a mail's text into its new words and the repeated earlier text.
    public static func split(_ text: String) -> Parts {
        let lines = text.components(separatedBy: "\n")
        if let i = lines.firstIndex(where: { $0.hasPrefix(">") }) {
            return Parts(fresh: lines[..<i].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines),
                         quoted: lines[i...].joined(separator: "\n"))
        }
        return Parts(fresh: text.trimmingCharacters(in: .whitespacesAndNewlines), quoted: nil)
    }
}

public enum FolderMatcher {
    public struct Hit: Hashable, Sendable, Identifiable {
        public var folder: MailFolder
        public var matched: [Range<String.Index>]   // the letters to highlight in folder.name
        public var isSuggested: Bool                // "Suggested" (recent or this sender's usual folder)
        public var id: String { folder.id }
    }
    /// Folders for the typed letters: any word of the name may match; recently used first.
    public static func hits(for typed: String, in folders: [MailFolder], recent: [String] = [], suggested: [String] = []) -> [Hit] {
        let t = typed.trimmingCharacters(in: .whitespaces).lowercased()
        return folders.compactMap { f -> Hit? in
            if t.isEmpty { return Hit(folder: f, matched: [], isSuggested: suggested.contains(f.id)) }
            guard let r = f.name.range(of: t, options: .caseInsensitive) else { return nil }
            return Hit(folder: f, matched: [r], isSuggested: suggested.contains(f.id))
        }.sorted { a, b in
            let ra = recent.firstIndex(of: a.folder.id) ?? Int.max, rb = recent.firstIndex(of: b.folder.id) ?? Int.max
            if a.isSuggested != b.isSuggested { return a.isSuggested }
            return ra != rb ? ra < rb : a.folder.name.localizedCaseInsensitiveCompare(b.folder.name) == .orderedAscending
        }
    }
}

public extension SearchQuery {
    /// "from:anna ferry has:attachment" → a query. First form: everything is plain words.
    static func parse(_ typed: String, now: Date = Date()) -> SearchQuery { SearchQuery(words: typed) }
}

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
    public static func captureLink(for message: MailMessage) -> URL {
        let safeSubject = message.subject.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
        let back = mailLink(messageID: message.messageID).absoluteString
            .replacingOccurrences(of: "(", with: "%28").replacingOccurrences(of: ")", with: "%29")
        var c = URLComponents(); c.scheme = "amspara"; c.host = "capture"
        c.queryItems = [URLQueryItem(name: "text", value: "\(message.subject) [Mail from \(message.from.display): \(safeSubject)](\(back))"),
                        URLQueryItem(name: "target", value: "inbox")]
        return c.url!
    }
}

/// Something that was just done and can be taken back for a few seconds.
public struct UndoableStep: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable { case moved(from: MailFolder, to: MailFolder), sent }
    public var id = UUID()
    public var kind: Kind
    public var messages: [MailMessage]
    public var words: String           // "Moved to Travel 2027"
    public var until: Date
    public init(kind: Kind, messages: [MailMessage], words: String, until: Date) {
        self.kind = kind; self.messages = messages; self.words = words; self.until = until
    }
}
