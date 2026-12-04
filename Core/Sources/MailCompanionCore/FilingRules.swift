import Foundation

/// Filing rules: mail from a sender (an address, or everyone at a domain) goes to a folder by itself.
public enum FilingRules {
    private static let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Does a rule fit a mail? `needsText` = only the mail's text can tell (a "Mail text" line, text not fetched yet).
    public enum Fit: Sendable, Equatable { case yes, no, needsText }

    /// True when the rule fits the mail without needing its text.
    public static func fits(_ rule: FilingRule, _ mail: MailMessage) -> Bool { fit(rule, mail, text: nil) == .yes }

    /// 0.9: all lines must fit (or any one of them, by the rule's choice); inside a line one of its comma choices is enough.
    public static func fit(_ rule: FilingRule, _ mail: MailMessage, text: String?) -> Fit {
        let lines = rule.lines.filter { !$0.choices.isEmpty }
        guard !lines.isEmpty else { return .no }
        if catchesAnyone(rule), lines.contains(where: { !$0.negate && ($0.field == .subject || $0.field == .body) && $0.choices.contains { subjectRefusal($0) != nil } }) {
            return .no                                                  // too thin for a rule that catches anyone's mail
        }
        var unknown = false
        for l in lines {
            let f = lineFit(l, mail, text: text)
            switch (rule.effectiveMatch, f) {
            case (.all, .no): return .no
            case (.any, .yes): return .yes
            case (_, .needsText): unknown = true
            default: break
            }
        }
        if unknown { return .needsText }
        return rule.effectiveMatch == .all ? .yes : .no
    }

    /// 0.17: a "does not have" line fits when the plain line would not fit (still unknown while the text is unknown).
    static func lineFit(_ line: RuleCondition, _ mail: MailMessage, text: String?) -> Fit {
        let f = plainLineFit(line, mail, text: text)
        guard line.negate else { return f }
        switch f { case .yes: return .no; case .no: return .yes; case .needsText: return .needsText }
    }

    private static func plainLineFit(_ line: RuleCondition, _ mail: MailMessage, text: String?) -> Fit {
        let c = line.choices
        switch line.field {
        case .from: return c.contains { personFits($0, mail.from) } ? .yes : .no
        case .to: return (mail.to + mail.cc).contains { p in c.contains { personFits($0, p) } } ? .yes : .no
        case .subject: return c.contains { wholeWords($0, in: mail.subject) } ? .yes : .no
        case .body:
            guard let text else { return .needsText }
            return c.contains { wholeWords($0, in: text) } ? .yes : .no
        }
    }

    /// "anna@example.com" = exactly that address; "@example.com" = everyone there; other words = in the name or the address.
    static func personFits(_ choice: String, _ p: Person) -> Bool {
        let a = p.address.trimmingCharacters(in: .whitespaces).lowercased()
        let c = choice.trimmingCharacters(in: .whitespaces).lowercased()
        if c.hasPrefix("@") { return a.hasSuffix(c) }
        if c.contains("@") { return a == c }
        return a.range(of: c, options: opts) != nil || p.name.range(of: c, options: opts) != nil
    }

    /// True when a rule could catch mail from anyone (no From line that must fit) — then its words must say enough.
    static func catchesAnyone(_ rule: FilingRule) -> Bool {
        rule.effectiveMatch == .any || !rule.lines.contains { $0.field == .from && !$0.negate && !$0.choices.isEmpty }
    }

    /// Why a whole rule must not be used, in plain words; nil when it is fine.
    public static func ruleRefusal(_ rule: FilingRule, own: [String]) -> String? {
        let lines = rule.lines.filter { !$0.choices.isEmpty }
        if lines.isEmpty { return "Type words in at least one line." }
        // 0.17: "does not have" lines alone (or mixed into an "any" rule) would catch nearly everyone.
        if lines.allSatisfy(\.negate) || (rule.effectiveMatch == .any && lines.contains(where: \.negate)) {
            return "Add a line that says who it is from, or what it has — “does not have” alone would catch everyone."
        }
        if let from = rule.fromFolderID, from == rule.folderID { return "“Look in” and “Move to” are the same folder." }
        for l in lines where l.field == .from || l.field == .to {
            for c in l.choices {
                if c.contains("@") {
                    guard let e = BlockRules.normalise(c) else { return "“\(c)” is not an address or a domain." }
                    if !l.negate, let no = refusal(of: e, own: own) { return no }
                } else if c.count < 3 { return "“\(c)” is too short — type more of the name." }
            }
        }
        if catchesAnyone(rule) {
            for l in lines where (l.field == .subject || l.field == .body) && !l.negate {
                for c in l.choices where subjectRefusal(c) != nil {
                    return "“\(c)” is too thin — type a few more words, or add a From line. This would catch too much mail."
                }
            }
        }
        return nil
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
        func key(_ r: FilingRule) -> String {
            r.effectiveMatch.rawValue + "|" + (r.fromFolderID ?? "") + "|"
                + r.lines.map { ($0.negate ? "!" : "") + $0.field.rawValue + ":" + $0.choices.joined(separator: ",").lowercased() }.joined(separator: "|")
        }
        var out = list
        if let i = out.firstIndex(where: { $0.id == rule.id || key($0) == key(rule) }) { out[i] = rule; return out }
        return out + [rule]
    }

    public static func removing(_ rule: FilingRule, from list: [FilingRule]) -> [FilingRule] { list.filter { $0.id != rule.id } }

    /// What the list shows for a rule's sender: the address, or "Everyone at example.com".
    public static func title(of rule: FilingRule) -> String { rule.sender.isEmpty ? "Any sender" : BlockRules.title(of: rule.sender) }

    /// True when a rule already exists for exactly this sender (any subject words).
    public static func hasRule(for sender: String, in list: [FilingRule]) -> Bool {
        let s = sender.lowercased()
        return list.contains { r in
            let l = r.lines
            return r.fromFolderID == nil && l.count == 1 && l[0].field == .from && !l[0].negate && l[0].choices.map { $0.lowercased() } == [s]
        }
    }

    /// 0.9: one line for the list: From “anna@example.com” and Subject “invoice”.
    /// 0.17: "In Receipts: …" when the rule looks in another folder than the Inbox (`fromFolderName` = that folder's name);
    /// "does not have" lines read "Subject does not have “invoice”".
    public static func summary(of rule: FilingRule, fromFolderName: String? = nil) -> String {
        let joiner = rule.effectiveMatch == .all ? " and " : " or "
        let body = rule.lines.filter { !$0.choices.isEmpty }
            .map { "\($0.field.title)\($0.negate ? " does not have" : "") “\($0.choices.joined(separator: ", "))”" }.joined(separator: joiner)
        guard rule.fromFolderID != nil else { return body }
        return "In \(fromFolderName ?? "another folder"): " + body
    }

    /// 0.17 rule preview: how many of these mails the rule fits (`yes`), and how many only the mail text can tell (`needsText`).
    public static func previewCount(rule: FilingRule, inbox: [MailMessage], texts: [String: String] = [:]) -> (yes: Int, needsText: Int) {
        var yes = 0, unknown = 0
        for m in inbox {
            switch fit(rule, m, text: texts[m.id]) { case .yes: yes += 1; case .needsText: unknown += 1; case .no: break }
        }
        return (yes, unknown)
    }

    /// 0.17 rule preview: the subjects of up to `limit` newest mails the rule fits.
    public static func previewSubjects(rule: FilingRule, inbox: [MailMessage], limit: Int = 3) -> [String] {
        Array(inbox.sorted { $0.date > $1.date }.lazy.filter { fit(rule, $0, text: nil) == .yes }.map(\.subject).prefix(limit))
    }

    /// The most mails looked at in one source folder per check.
    public static let perFolderLimit = 200

    /// Folders where mail may never be filed by a rule.
    public static func isFilable(_ folder: MailFolder) -> Bool { folder.role == .other || folder.role == .archive }

    /// Which mails of the Inboxes go to which folder. The first rule that fits wins. Skipped: mails in `skip` (already tried),
    /// blocked senders, refused rules, a folder that is gone, in another account, or an Inbox/Sent/Drafts/Trash/Junk.
    /// `texts`: mail texts known so far (message id → text) for "Mail text" lines.
    public static func plan(inbox: [MailMessage], rules: [FilingRule], folders: [MailFolder], blocked: [String], own: [String],
                            skip: Set<String> = [], texts: [String: String] = [:],
                            others: [MailMessage] = []) -> [(folder: MailFolder, mails: [MailMessage])] {
        work(inbox: inbox, others: others, rules: rules, folders: folders, blocked: blocked, own: own, skip: skip, texts: texts).plan
    }

    /// Mails whose text must be fetched before the rules can decide (a "Mail text" line comes first for them).
    public static func wantText(inbox: [MailMessage], rules: [FilingRule], folders: [MailFolder], blocked: [String], own: [String],
                                skip: Set<String> = [], texts: [String: String] = [:],
                                others: [MailMessage] = []) -> [MailMessage] {
        work(inbox: inbox, others: others, rules: rules, folders: folders, blocked: blocked, own: own, skip: skip, texts: texts).want
    }

    private static func work(inbox: [MailMessage], others: [MailMessage], rules: [FilingRule], folders: [MailFolder], blocked: [String], own: [String],
                             skip: Set<String>, texts: [String: String]) -> (plan: [(folder: MailFolder, mails: [MailMessage])], want: [MailMessage]) {
        let mine = Set(own.map { $0.trimmingCharacters(in: .whitespaces).lowercased() })
        let usable = rules.filter { ruleRefusal($0, own: own) == nil }
        var order: [String] = [], byFolder: [String: (MailFolder, [MailMessage])] = [:], want: [MailMessage] = []
        // 0.17: mails of other folders count only for rules that look in that folder; the folder must be one a rule may file from
        // (never Inbox/Sent/Drafts/Trash/Junk), and at most `perFolderLimit` newest mails of each are looked at.
        let sources = Set(rules.compactMap(\.fromFolderID))
        let okFolders = Set(folders.filter { sources.contains($0.id) && isFilable($0) }.map(\.id))
        var seen: [String: Int] = [:]
        let extra = others.sorted { $0.date > $1.date }.filter { m in
            guard okFolders.contains(m.folderID) else { return false }
            seen[m.folderID, default: 0] += 1
            return seen[m.folderID]! <= perFolderLimit
        }
        for (mail, isExtra) in inbox.map({ ($0, false) }) + extra.map({ ($0, true) }) where !skip.contains(mail.id) && !BlockRules.isBlocked(mail.from.address, by: blocked) {
            let fromMe = mine.contains(mail.from.address.trimmingCharacters(in: .whitespaces).lowercased())
            for rule in usable {
                if isExtra ? rule.fromFolderID != mail.folderID : rule.fromFolderID != nil { continue }
                if fromMe, catchesAnyone(rule) { continue }                     // never your own mail by a rule for anyone
                guard let f = folders.first(where: { $0.id == rule.folderID }), isFilable(f), f.accountID == mail.accountID, f.id != mail.folderID else { continue }
                let r = fit(rule, mail, text: texts[mail.id])
                if r == .no { continue }
                if r == .needsText { want.append(mail); break }                 // the first rule must decide before later ones
                if byFolder[f.id] == nil { order.append(f.id); byFolder[f.id] = (f, []) }
                byFolder[f.id]!.1.append(mail)
                break
            }
        }
        return (order.compactMap { byFolder[$0] }.map { (folder: $0.0, mails: $0.1) }, want)
    }

    /// "3 filed to Receipts" / "3 filed to Receipts, 1 to Travel 2027"; nil when nothing is filed.
    public static func line(for plan: [(folder: MailFolder, mails: [MailMessage])]) -> String? {
        let parts = plan.filter { !$0.mails.isEmpty }
        guard let first = parts.first else { return nil }
        let rest = parts.dropFirst().map { ", \($0.mails.count) to \($0.folder.name)" }.joined()
        return "\(first.mails.count) filed to \(first.folder.name)" + rest
    }
}
