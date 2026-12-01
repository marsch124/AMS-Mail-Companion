import Foundation

/// Filing rules: mail from a sender (an address, or everyone at a domain) goes to a folder by itself.
public enum FilingRules {
    private static let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// True when the rule's sender and subject words fit the mail.
    public static func fits(_ rule: FilingRule, _ mail: MailMessage) -> Bool {
        let a = mail.from.address.trimmingCharacters(in: .whitespaces).lowercased()
        guard let at = a.lastIndex(of: "@") else { return false }
        let words = (rule.subjectContains ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if rule.sender.isEmpty {                       // "anyone": only with subject words that are not too thin
            // Whole words only ("app" never catches "happy" or "Apple"): the words in this order, each a whole word of the subject.
            return subjectRefusal(words) == nil && wholeWords(words, in: mail.subject)
        }
        guard rule.sender == a || rule.sender == String(a[at...]) else { return false }
        return words.isEmpty || mail.subject.range(of: words, options: opts) != nil
    }

    /// Why a sender must not get a rule, in plain words; nil when it is fine. `own` = the user's own addresses.
    public static func refusal(of sender: String, own: [String]) -> String? {
        let mine = own.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        if mine.contains(sender) { return "That is your own address." }
        guard sender.hasPrefix("@") else { return nil }
        let d = String(sender.dropFirst())
        if mine.contains(where: { $0.hasSuffix("@" + d) }) { return "That is your own mail provider — make rules for single addresses there instead." }
        if BlockRules.sharedProviders.contains(d) { return "Too many people use \(d) — make rules for single addresses there instead." }
        return nil
    }

    private static let fillerWords: Set<String> = ["re", "fwd", "fw", "sv", "aw", "the", "a", "and", "for", "your", "you"]

    /// Why subject words are too thin for a rule that catches mail from anyone; nil when fine.
    public static func subjectRefusal(_ words: String) -> String? {
        let tokens = words.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let meaningful = tokens.filter { !fillerWords.contains($0) }
        let letters = meaningful.reduce(0) { $0 + $1.filter(\.isLetter).count }
        return meaningful.isEmpty || letters < 4 ? "Type a few more words of the subject — this would catch too much mail." : nil
    }

    /// True when the words appear one after the other as whole words of the subject (capitals and accents do not matter).
    static func wholeWords(_ words: String, in subject: String) -> Bool {
        func tokens(_ s: String) -> [String] {
            s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        }
        let w = tokens(words), s = tokens(subject)
        guard !w.isEmpty, s.count >= w.count else { return false }
        return (0...(s.count - w.count)).contains { i in Array(s[i..<(i + w.count)]) == w }
    }

    /// A mail's subject without "Re:" / "Fwd:" in front, to start from when making a subject rule.
    public static func cleanSubject(_ subject: String) -> String {
        var s = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        while let r = s.range(of: #"^(re|fwd|fw|sv|aw)\s*:\s*"#, options: [.regularExpression, .caseInsensitive]) { s.removeSubrange(r) }
        return s
    }

    /// The list with the rule added; an older rule with the same sender and the same subject words is replaced.
    public static func adding(_ rule: FilingRule, to list: [FilingRule]) -> [FilingRule] {
        func words(_ r: FilingRule) -> String { (r.subjectContains ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        var out = list
        if let i = out.firstIndex(where: { $0.sender == rule.sender && words($0) == words(rule) }) { out[i] = rule; return out }
        return out + [rule]
    }

    public static func removing(_ rule: FilingRule, from list: [FilingRule]) -> [FilingRule] { list.filter { $0.id != rule.id } }

    /// What the list shows for a rule's sender: the address, or "Everyone at example.com".
    public static func title(of rule: FilingRule) -> String { rule.sender.isEmpty ? "Any sender" : BlockRules.title(of: rule.sender) }

    /// True when a rule already exists for exactly this sender (any subject words).
    public static func hasRule(for sender: String, in list: [FilingRule]) -> Bool { list.contains { !$0.sender.isEmpty && $0.sender == sender.lowercased() } }

    /// Folders where mail may never be filed by a rule.
    public static func isFilable(_ folder: MailFolder) -> Bool { folder.role == .other || folder.role == .archive }

    /// Which mails of the Inboxes go to which folder. The first rule that fits wins. Skipped: mails in `skip` (already tried),
    /// blocked senders, rules with a refused sender, a folder that is gone, in another account, or an Inbox/Sent/Drafts/Trash/Junk.
    public static func plan(inbox: [MailMessage], rules: [FilingRule], folders: [MailFolder], blocked: [String], own: [String],
                            skip: Set<String> = []) -> [(folder: MailFolder, mails: [MailMessage])] {
        let mine = Set(own.map { $0.trimmingCharacters(in: .whitespaces).lowercased() })
        let usable = rules.filter { refusal(of: $0.sender, own: own) == nil && ($0.sender != "" || subjectRefusal($0.subjectContains ?? "") == nil) }
        var order: [String] = [], byFolder: [String: (MailFolder, [MailMessage])] = [:]
        for mail in inbox where !skip.contains(mail.id) && !BlockRules.isBlocked(mail.from.address, by: blocked) {
            for rule in usable where fits(rule, mail) {
                if rule.sender.isEmpty, mine.contains(mail.from.address.trimmingCharacters(in: .whitespaces).lowercased()) { continue }   // never your own mail
                guard let f = folders.first(where: { $0.id == rule.folderID }), isFilable(f), f.accountID == mail.accountID, f.id != mail.folderID else { continue }
                if byFolder[f.id] == nil { order.append(f.id); byFolder[f.id] = (f, []) }
                byFolder[f.id]!.1.append(mail)
                break
            }
        }
        return order.compactMap { byFolder[$0] }.map { (folder: $0.0, mails: $0.1) }
    }

    /// "3 filed to Receipts" / "3 filed to Receipts, 1 to Travel 2027"; nil when nothing is filed.
    public static func line(for plan: [(folder: MailFolder, mails: [MailMessage])]) -> String? {
        let parts = plan.filter { !$0.mails.isEmpty }
        guard let first = parts.first else { return nil }
        let rest = parts.dropFirst().map { ", \($0.mails.count) to \($0.folder.name)" }.joined()
        return "\(first.mails.count) filed to \(first.folder.name)" + rest
    }
}
