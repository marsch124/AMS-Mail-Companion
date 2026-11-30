import Foundation

/// Filing rules: mail from a sender (an address, or everyone at a domain) goes to a folder by itself.
public enum FilingRules {
    private static let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// True when the rule's sender and subject words fit the mail.
    public static func fits(_ rule: FilingRule, _ mail: MailMessage) -> Bool {
        let a = mail.from.address.trimmingCharacters(in: .whitespaces).lowercased()
        guard let at = a.lastIndex(of: "@") else { return false }
        guard rule.sender == a || rule.sender == String(a[at...]) else { return false }
        let words = (rule.subjectContains ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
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

    /// The list with the rule added; an older rule with the same sender and the same subject words is replaced.
    public static func adding(_ rule: FilingRule, to list: [FilingRule]) -> [FilingRule] {
        func words(_ r: FilingRule) -> String { (r.subjectContains ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        var out = list
        if let i = out.firstIndex(where: { $0.sender == rule.sender && words($0) == words(rule) }) { out[i] = rule; return out }
        return out + [rule]
    }

    public static func removing(_ rule: FilingRule, from list: [FilingRule]) -> [FilingRule] { list.filter { $0.id != rule.id } }

    /// What the list shows for a rule's sender: the address, or "Everyone at example.com".
    public static func title(of rule: FilingRule) -> String { BlockRules.title(of: rule.sender) }

    /// True when a rule already exists for exactly this sender (any subject words).
    public static func hasRule(for sender: String, in list: [FilingRule]) -> Bool { list.contains { $0.sender == sender.lowercased() } }

    /// Folders where mail may never be filed by a rule.
    public static func isFilable(_ folder: MailFolder) -> Bool { folder.role == .other || folder.role == .archive }

    /// Which mails of the Inboxes go to which folder. The first rule that fits wins. Skipped: mails in `skip` (already tried),
    /// blocked senders, rules with a refused sender, a folder that is gone, in another account, or an Inbox/Sent/Drafts/Trash/Junk.
    public static func plan(inbox: [MailMessage], rules: [FilingRule], folders: [MailFolder], blocked: [String], own: [String],
                            skip: Set<String> = []) -> [(folder: MailFolder, mails: [MailMessage])] {
        let usable = rules.filter { refusal(of: $0.sender, own: own) == nil }
        var order: [String] = [], byFolder: [String: (MailFolder, [MailMessage])] = [:]
        for mail in inbox where !skip.contains(mail.id) && !BlockRules.isBlocked(mail.from.address, by: blocked) {
            for rule in usable where fits(rule, mail) {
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
