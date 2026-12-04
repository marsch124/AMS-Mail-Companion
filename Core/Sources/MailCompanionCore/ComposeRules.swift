import Foundation

/// What `ComposeRules.problems` found: `blocking` stops Send, `warnings` need one more press.
public struct MailProblems: Hashable, Sendable {
    public var blocking: [String] = []
    public var warnings: [String] = []
    public init(blocking: [String] = [], warnings: [String] = []) { self.blocking = blocking; self.warnings = warnings }
    public var isEmpty: Bool { blocking.isEmpty && warnings.isEmpty }
}

/// The rules of writing: replying, forwarding, checking before sending, reading typed addresses.
public enum ComposeRules {
    static let attachmentWords = ["attach", "enclosed", "enclosing", "enclosure", "bifogar", "bifogad", "bifogat", "bifogas", "bilaga",
                                  "anbei", "anhang", "anhänge", "angehängt", "beigefügt", "beiliegend"]
    static let forwardMarker = "---------- Forwarded message ----------"

    /// "3 Jun 2027 at 09:00" — the same words in every language of the Mac.
    public static func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d MMM yyyy 'at' HH:mm"
        return f.string(from: date)
    }

    static func prefixed(_ subject: String, _ prefix: String, alsoCounts: [String]) -> String {
        let s = subject.trimmingCharacters(in: .whitespaces)
        let lower = s.lowercased()
        if ([prefix] + alsoCounts).contains(where: { lower.hasPrefix($0.lowercased()) }) { return s }
        return prefix + " " + s
    }

    static func references(of m: MailMessage) -> [String] {
        var seen = Set<String>()
        return (m.references + [m.messageID]).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    static func same(_ a: Person, _ b: Person) -> Bool { a.address.lowercased() == b.address.lowercased() }

    /// Takes away doubles and my own addresses, and anyone in `already`.
    static func clean(_ people: [Person], mine: [String], already: [Person] = []) -> [Person] {
        let mine = Set(mine.map { $0.lowercased() })
        var out: [Person] = []
        for p in people where !mine.contains(p.address.lowercased()) && !(already + out).contains(where: { same($0, p) }) { out.append(p) }
        return out
    }

    public static func reply(to m: MailMessage, body: MailBody?, all: Bool, myAddresses: [String], now: Date = Date()) -> OutgoingMail {
        let fromMe = myAddresses.contains { $0.lowercased() == m.from.address.lowercased() }
        // Answering a mail of my own goes to the people I wrote to.
        var to = fromMe ? m.to : [m.from]
        var cc: [Person] = []
        if all {
            to += fromMe ? [] : m.to
            cc = m.cc
        }
        to = clean(to, mine: myAddresses)
        cc = clean(cc, mine: myAddresses, already: to)
        let header = "On \(dateText(m.date)), \(m.from.display) wrote:"
        let quoted = (body?.text ?? "").components(separatedBy: "\n").map { $0.isEmpty ? ">" : "> " + $0 }.joined(separator: "\n")
        let text = "\n" + header + (body == nil ? "" : "\n" + quoted)
        return OutgoingMail(accountID: m.accountID, to: to, cc: cc, subject: prefixed(m.subject, "Re:", alsoCounts: ["sv:", "aw:", "vs:"]),
                            text: text, inReplyTo: m.messageID, references: references(of: m))
    }

    public static func forward(_ m: MailMessage, body: MailBody?, myAddresses: [String] = [], now: Date = Date()) -> OutgoingMail {
        func line(_ p: Person) -> String { p.name.isEmpty ? p.address : "\(p.name) <\(p.address)>" }
        var block = [forwardMarker, "From: \(line(m.from))", "Date: \(dateText(m.date))", "Subject: \(m.subject)"]
        if !m.to.isEmpty { block.append("To: " + m.to.map(line).joined(separator: ", ")) }
        let text = "\n\n" + block.joined(separator: "\n") + "\n\n" + (body?.text ?? "")
        return OutgoingMail(accountID: m.accountID, subject: prefixed(m.subject, "Fwd:", alsoCounts: ["fw:"]), text: text, references: references(of: m))
    }

    // MARK: Checking

    static func looksLikeAddress(_ a: String) -> Bool {
        let parts = a.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !a.contains(where: { $0.isWhitespace || $0 == "," || $0 == "<" || $0 == ">" }) else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".") && !domain.contains("..")
    }
    public static func isValid(_ p: Person) -> Bool { looksLikeAddress(p.address) }

    /// The lines the writer typed: no quoted lines, nothing after the "Forwarded message" mark.
    static func ownLines(_ text: String) -> [String] {
        var out: [String] = []
        for line in text.components(separatedBy: "\n") {
            if line.trimmingCharacters(in: .whitespaces) == forwardMarker { break }
            if line.trimmingCharacters(in: .whitespaces).hasPrefix(">") { continue }
            out.append(line)
        }
        return out
    }
    public static func mentionsAttachment(_ text: String) -> Bool {
        let own = ownLines(text).joined(separator: "\n").lowercased()
        return attachmentWords.contains { own.contains($0) }
    }

    public static func problems(_ mail: OutgoingMail) -> MailProblems {
        var p = MailProblems()
        let everyone = mail.to + mail.cc + mail.bcc
        if everyone.isEmpty { p.blocking.append("Add someone to send to") }
        for person in everyone where !isValid(person) { p.blocking.append("\(person.address) does not look like a mail address") }
        if mail.subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { p.warnings.append("No subject — send anyway?") }
        if mail.attachmentPaths.isEmpty && mentionsAttachment(mail.text) { p.warnings.append("You mention an attachment but none is added") }
        // 0.17 "Check names": a crowd, and a greeting for someone who is not among the people written to.
        if everyone.count >= manyPeople { p.warnings.append("This goes to \(everyone.count) people — is that right?") }
        if let name = greetingName(mail.text), !everyone.isEmpty, !greetsAnyone(name, in: everyone) {
            p.warnings.append("The mail says “\(name)”, but nobody you write to is called \(name)")
        }
        return p
    }

    public static let manyPeople = 8
    static let notNames: Set<String> = ["all", "everyone", "everybody", "team", "there", "folks", "guys", "both", "friends", "sir", "madam", "again", "alla", "dig"]

    /// "Hi Anna," / "Dear Anna Berg" / "Hej Anna!" at the top of what the user wrote → "Anna"; nil when there is no greeting with a name.
    public static func greetingName(_ text: String) -> String? {
        guard let first = ownLines(text).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?.trimmingCharacters(in: .whitespaces),
              let re = try? NSRegularExpression(pattern: "^(?:hi|hello|hey|dear|hej|hallå|hallo|hi there,?|liebe|lieber|kära|käre)\\s+([\\p{Lu}][\\p{L}'’-]+)", options: [.caseInsensitive]),
              let m = re.firstMatch(in: first, range: NSRange(first.startIndex..., in: first)), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: first) else { return nil }
        let name = String(first[r])
        // The match is case-insensitive for the greeting word only if the name itself starts with a capital letter.
        guard name.first?.isUppercase == true, !notNames.contains(name.lowercased()) else { return nil }
        return name
    }

    static func greetsAnyone(_ name: String, in people: [Person]) -> Bool {
        let n = name.lowercased()
        return people.contains { p in
            let tokens = p.name.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
            let local = p.address.lowercased().components(separatedBy: "@").first ?? ""
            return tokens.contains(n) || local.components(separatedBy: CharacterSet.letters.inverted).contains(n) || local.hasPrefix(n)
        }
    }

    // MARK: Typing

    /// "Anna Berg <anna@example.com>, jonas@example.com" → two people. Commas and semicolons split; nothing is dropped,
    /// so a typo stays visible as a marked chip.
    public static func parsePeople(_ typed: String) -> [Person] {
        var parts: [String] = [], current = "", inQuote = false, inAngle = false
        for ch in typed {
            if ch == "\"" { inQuote.toggle() }
            if ch == "<" && !inQuote { inAngle = true }
            if ch == ">" && !inQuote { inAngle = false }
            if (ch == "," || ch == ";") && !inQuote && !inAngle { parts.append(current); current = "" } else { current.append(ch) }
        }
        parts.append(current)
        return parts.compactMap { raw in
            let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !s.isEmpty else { return nil }
            if let open = s.lastIndex(of: "<"), let close = s.lastIndex(of: ">"), open < close {
                let address = s[s.index(after: open)..<close].trimmingCharacters(in: .whitespaces)
                let name = s[..<open].trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"")))
                return Person(name: name, address: address)
            }
            return Person(address: s.trimmingCharacters(in: CharacterSet(charactersIn: "<>")))
        }
    }

    /// The account to write from: the one the original arrived in; else the first.
    public static func fromAccount(for original: MailMessage?, accounts: [MailAccount]) -> String? {
        if let o = original, accounts.contains(where: { $0.id == o.accountID }) { return o.accountID }
        return accounts.first?.id
    }

    // MARK: Standard answers and the From line

    /// Where the quoted mail starts: the "On … wrote:" line before a "> " line, or the "Forwarded message" mark.
    static func quoteStart(in text: String) -> String.Index? {
        var lineStart = text.startIndex
        var previous: (start: String.Index, line: String)?
        while lineStart < text.endIndex {
            let lineEnd = text[lineStart...].firstIndex(of: "\n") ?? text.endIndex
            let line = String(text[lineStart..<lineEnd])
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed == forwardMarker { return lineStart }
            if trimmed.hasPrefix(">") { return (previous.map { $0.line.hasPrefix("On ") && $0.line.hasSuffix("wrote:") } ?? false) ? previous!.start : lineStart }
            previous = (lineStart, trimmed)
            lineStart = lineEnd < text.endIndex ? text.index(after: lineEnd) : text.endIndex
        }
        if let p = previous, p.line.hasPrefix("On "), p.line.hasSuffix("wrote:") { return p.start }
        return nil
    }

    /// Puts a standard answer into the text: at the cursor (`offset` characters from the start) when there is one,
    /// else at the top of the new words, above any quoted mail.
    public static func insertAnswer(_ answer: String, into text: String, atOffset offset: Int? = nil) -> String {
        if let offset, offset >= 0, offset <= text.count {
            let i = text.index(text.startIndex, offsetBy: offset)
            return String(text[..<i]) + answer + String(text[i...])
        }
        let cut = quoteStart(in: text) ?? text.endIndex
        let own = String(text[..<cut]).trimmingCharacters(in: .whitespacesAndNewlines)
        let rest = String(text[cut...])
        var out = own.isEmpty ? answer : own + "\n\n" + answer
        if !rest.isEmpty { out += "\n\n" + rest }
        return out
    }

    /// The From line: "Anna Berg <anna@example.com>" when a name is set, else just the address.
    public static func fromLine(_ account: MailAccount) -> String {
        let name = (account.personName ?? "").trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? account.address : "\(name) <\(account.address)>"
    }
}
