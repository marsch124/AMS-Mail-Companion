import Foundation

public enum SenderSuggestions {
    /// The folders where mails from this sender were filed most often (never Inbox, Sent, Drafts, Trash, Junk).
    public static func folderIDs(for sender: Person, in store: MailStoring, limit: Int = 3) -> [String] {
        guard limit > 0, let mails = try? store.messages(fromAddress: sender.address) else { return [] }
        let roles = Dictionary(((try? store.folders()) ?? []).map { ($0.id, $0.role) }, uniquingKeysWith: { a, _ in a })
        let skip: Set<FolderRole> = [.inbox, .sent, .drafts, .trash, .junk]
        var count: [String: Int] = [:], newest: [String: Date] = [:]
        for m in mails where m.from.address.caseInsensitiveCompare(sender.address) == .orderedSame {
            let id = m.folderID
            if let role = roles[id], skip.contains(role) { continue }
            if roles[id] == nil, m.folderPath.uppercased() == "INBOX" { continue }
            count[id, default: 0] += 1
            newest[id] = max(newest[id] ?? .distantPast, m.date)
        }
        return count.keys.sorted {
            count[$0]! != count[$1]! ? count[$0]! > count[$1]! : (newest[$0]! != newest[$1]! ? newest[$0]! > newest[$1]! : $0 < $1)
        }.prefix(limit).map { $0 }
    }
}

<<<<<<< HEAD
public enum KeyMap {
    /// Keys that two or more actions use, after the user's changes.
    public static func clashes(in settings: AppSettings) -> [KeyStroke: [MailAction]] {
        var by: [KeyStroke: [MailAction]] = [:]
        for a in MailAction.allCases { if let k = settings.key(for: a) { by[k, default: []].append(a) } }
        return by.filter { $0.value.count > 1 }
    }
    /// The action a key press means (the first one in the list if two share the key).
    public static func action(for stroke: KeyStroke, in settings: AppSettings) -> MailAction? {
        MailAction.allCases.first { settings.key(for: $0) == stroke }
=======
public enum ComposeChecks {
    private static let attachWords = try! NSRegularExpression(
        pattern: #"\b(attach|attached|attaching|attachment|attachments|enclosed|enclosing|enclosure|enclosures|bifogar|bifogat|bifogad|bifogade|bifogas|bilaga|bilagan|bilagor|anbei|anhang|anhänge|angehängt|beigefügt|beiliegend)\b"#,
        options: .caseInsensitive)

    /// True when the NEW words (not the quoted text) talk about an attachment.
    public static func mentionsAttachment(_ text: String) -> Bool {
        let fresh = QuoteFolder.split(text).fresh
        return attachWords.firstMatch(in: fresh, range: NSRange(fresh.startIndex..., in: fresh)) != nil
    }

    /// Plain sentences about what is missing before sending. Empty = fine.
    public static func problems(_ mail: OutgoingMail) -> [String] {
        var out: [String] = []
        let all = mail.to + mail.cc + mail.bcc
        if all.isEmpty { out.append("No one to send to") }
        else if let bad = all.first(where: { !looksLikeAddress($0.address) }) { out.append("The address \"\(bad.address)\" does not look right") }
        if mail.subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { out.append("No subject") }
        if mail.attachmentPaths.isEmpty, mentionsAttachment(mail.text) { out.append("You mention an attachment but none is added") }
        return out
    }
    private static func looksLikeAddress(_ a: String) -> Bool {
        let p = a.trimmingCharacters(in: .whitespaces).split(separator: "@", omittingEmptySubsequences: false)
        return p.count == 2 && !p[0].isEmpty && p[1].contains(".") && !p[1].hasPrefix(".") && !p[1].hasSuffix(".") && !a.contains(" ")
    }
}

public enum Drafting {
    private static let replyPrefix = try! NSRegularExpression(pattern: #"^(re|sv|aw|vs)\s*(\[\d+\]|\(\d+\))?\s*:"#, options: .caseInsensitive)
    private static let forwardPrefix = try! NSRegularExpression(pattern: #"^(fwd|fw|wg|vb)\s*(\[\d+\]|\(\d+\))?\s*:"#, options: .caseInsensitive)
    private static func has(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }

    public static func reply(to message: MailMessage, body: MailBody?, all: Bool, me: [String]) -> OutgoingMail {
        let mine = Set(me.map { $0.lowercased() })
        func notMine(_ p: Person) -> Bool { !mine.contains(p.address.lowercased()) }
        var to: [Person], cc: [Person] = []
        if mine.contains(message.from.address.lowercased()) { to = message.to.filter(notMine) }   // answering my own mail
        else { to = [message.from] }
        if all {
            to += message.to.filter(notMine)
            cc = message.cc.filter(notMine)
        }
        to = unique(to); cc = unique(cc, excluding: to)
        let subject = message.subject.trimmingCharacters(in: .whitespaces)
        let text = "\n\n" + attribution(message) + "\n" + quote(body?.text ?? message.preview)
        return OutgoingMail(accountID: message.accountID, to: to, cc: cc,
                            subject: has(replyPrefix, subject) ? subject : "Re: " + subject, text: text,
                            inReplyTo: message.messageID, references: chain(message))
    }

    public static func forward(_ message: MailMessage, body: MailBody?) -> OutgoingMail {
        let subject = message.subject.trimmingCharacters(in: .whitespaces)
        var head = "\n\nBegin forwarded message:\n\nFrom: \(address(message.from))\nSubject: \(message.subject)\nDate: \(dateText(message.date))\n"
        if !message.to.isEmpty { head += "To: \(message.to.map(address).joined(separator: ", "))\n" }
        if !message.cc.isEmpty { head += "Cc: \(message.cc.map(address).joined(separator: ", "))\n" }
        return OutgoingMail(accountID: message.accountID, subject: has(forwardPrefix, subject) ? subject : "Fwd: " + subject,
                            text: head + "\n" + (body?.text ?? message.preview), inReplyTo: message.messageID, references: chain(message))
    }

    private static func address(_ p: Person) -> String { p.name.isEmpty ? p.address : "\(p.name) <\(p.address)>" }
    private static func attribution(_ m: MailMessage) -> String { "On \(dateText(m.date)), \(m.from.display) wrote:" }
    private static func dateText(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d MMM yyyy 'at' HH:mm"; return f.string(from: d)
    }
    private static func quote(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .newlines).components(separatedBy: "\n").map { l in
            l.isEmpty ? ">" : (l.hasPrefix(">") ? ">" + l : "> " + l)
        }.joined(separator: "\n")
    }
    private static func chain(_ m: MailMessage) -> [String] {
        var out: [String] = []
        for id in m.references + [m.messageID] where !id.isEmpty && !out.contains(id) { out.append(id) }
        return out
    }
    private static func unique(_ people: [Person], excluding: [Person] = []) -> [Person] {
        var seen = Set(excluding.map { $0.address.lowercased() })
        return people.filter { seen.insert($0.address.lowercased()).inserted }
>>>>>>> wt-settings
    }
}
